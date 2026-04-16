--- @module config
--- @license MIT
--- Configuration extraction and Schedule-X config assembly.

local function load_module(path)
  return require(quarto.utils.resolve_path(path):gsub("%.lua$", ""))
end

local utils = load_module("_modules/utils.lua")
local events_mod = load_module("_modules/events.lua")

local M = {}

--- Check if an event field is missing or blank.
--- @param value any
--- @return boolean
local function is_missing_event_value(value)
  if value == nil then
    return true
  end
  if type(value) == "string" then
    return value:match("^%s*$") ~= nil
  end
  return false
end

--- Validate required event fields for a normalized event list.
--- @param events table
--- @param source string
--- @return string|nil
local function validate_event_list(events, source)
  for index, event in ipairs(events or {}) do
    if type(event) ~= "table" then
      return string.format("Could not parse %s: event %d is not an object.", source, index)
    end

    local missing = {}
    if is_missing_event_value(event.id) then table.insert(missing, "id") end
    if is_missing_event_value(event.start) then table.insert(missing, "start") end
    if is_missing_event_value(event["end"]) then table.insert(missing, "end") end

    if #missing > 0 then
      return string.format(
        "Could not parse %s: event %d is missing required field(s): %s.",
        source,
        index,
        table.concat(missing, ", ")
      )
    end
  end

  return nil
end

--- Parse events value from table or JSON string.
--- @param value any
--- @return table|nil, string|nil
local function parse_events_value(value)
  if type(value) == "table" then
    local normalized = events_mod.normalize_events(value)
    local validation_error = validate_event_list(normalized, "events")
    if validation_error then
      return nil, validation_error
    end
    return normalized, nil
  end

  if type(value) == "string" then
    local text = value:match("^%s*(.-)%s*$")
    if text == "" then
      return {}, nil
    end

    if text:sub(1, 1) == "[" or text:sub(1, 1) == "{" then
      local ok, decoded = pcall(pandoc.json.decode, text)
      if not ok or type(decoded) ~= "table" then
        return nil, "Could not parse inline JSON events: invalid JSON payload."
      end

      local normalized
      if utils.is_array(decoded) then
        normalized = events_mod.normalize_events(decoded)
      else
        normalized = events_mod.normalize_events({ decoded })
      end

      local validation_error = validate_event_list(normalized, "inline JSON events")
      if validation_error then
        return nil, validation_error
      end

      return normalized, nil
    end

    return nil, "Could not parse events: expected YAML table/list or inline JSON string."
  end

  if value == nil then
    return {}, nil
  end

  return nil, "Could not parse events: expected YAML table/list or inline JSON string."
end

--- Infer delimiter from file extension.
--- @param path string
--- @return string
local function infer_file_separator(path)
  local lower = (path or ""):lower()
  if lower:match("%.csv$") then
    return ","
  end
  if lower:match("%.tsv$") then
    return "\t"
  end
  return "\t"
end

--- Convert view name to Schedule-X createView call name.
--- @param view string
--- @return string
local function to_view_ctor(view)
  if view == "month-grid" then
    return "MonthGrid"
  end
  if view == "month-agenda" then
    return "MonthAgenda"
  end
  return view:sub(1, 1):upper() .. view:sub(2)
end

--- Normalize arbitrary object keys to camelCase recursively.
--- @param value any
--- @return table|nil
local function normalize_object(value)
  if type(value) ~= "table" then
    return nil
  end

  local normalized = {}
  for key, item in pairs(value) do
    local normalized_key = type(key) == "string" and utils.camel_case(key) or key
    if type(item) == "table" then
      normalized[normalized_key] = normalize_object(item)
    else
      normalized[normalized_key] = utils.normalize_scalar(item)
    end
  end

  return normalized
end

--- Normalize calendars metadata to Schedule-X format.
--- @param calendars table|nil
--- @return table|nil
local function normalize_calendars(calendars)
  if type(calendars) ~= "table" then
    return nil
  end

  local normalized = {}
  for calendar_id, calendar in pairs(calendars) do
    if type(calendar) == "table" then
      normalized[calendar_id] = {
        colorName = utils.normalize_scalar(calendar["color-name"] or calendar.colorName or calendar_id),
        lightColors = {
          main = utils.normalize_scalar(calendar["light-main"]),
          container = utils.normalize_scalar(calendar["light-container"]),
          onContainer = utils.normalize_scalar(calendar["light-on-container"]),
        },
        darkColors = {
          main = utils.normalize_scalar(calendar["dark-main"]),
          container = utils.normalize_scalar(calendar["dark-container"]),
          onContainer = utils.normalize_scalar(calendar["dark-on-container"]),
        },
      }
    end
  end

  return normalized
end

--- Build JavaScript view constructor calls.
--- @param views any
--- @return string
local function build_views_js(views)
  local view_calls = {}

  if type(views) == "string" then
    for value in views:gmatch("[^,]+") do
      local view = value:match("^%s*(.-)%s*$")
      if view ~= "" then
        table.insert(view_calls, "window.SXCalendar.createView" .. to_view_ctor(view) .. "()")
      end
    end
  elseif type(views) == "table" then
    for _, value in ipairs(views) do
      local view = utils.to_plain_string(value)
      if view ~= "" then
        table.insert(view_calls, "window.SXCalendar.createView" .. to_view_ctor(view) .. "()")
      end
    end
  end

  if #view_calls == 0 then
    return "window.SXCalendar.createViewWeek()"
  end

  return table.concat(view_calls, ", ")
end

--- Resolve merged config from YAML metadata and shortcode kwargs.
--- @param args table
--- @param kwargs table
--- @param body table
--- @param meta table
--- @return table, string|nil
function M.resolve_config(args, kwargs, body, meta)
  local cfg_name = (args and args[1]) and utils.to_plain_string(args[1]) or nil
  local meta_source = (type(meta) == "table" and meta.schedulex and meta) or (type(body) == "table" and body.schedulex and body) or {}
  local meta_sx = utils.meta_to_lua(meta_source.schedulex or {})
  local yaml_cfg = (cfg_name and meta_sx[cfg_name]) or {}

  local cfg = {}
  for key, value in pairs(yaml_cfg) do
    cfg[utils.camel_case(key)] = utils.meta_to_lua(value)
  end
  for key, value in pairs(kwargs) do
    cfg[utils.camel_case(key)] = utils.meta_to_lua(value)
  end

  return cfg, cfg_name
end

--- Build Schedule-X config properties as JS property lines.
--- @param cfg table
--- @return table|nil, string|nil
function M.build_config_props(cfg)
  local views_js = build_views_js(cfg.views or "week")

  local events, events_error = parse_events_value(cfg.events)
  if events_error then
    return nil, events_error
  end

  if cfg.file then
    local file_path = utils.to_plain_string(cfg.file)
    local sep_value = cfg.fileSep
    local separator = events_mod.decode_separator(utils.to_plain_string(sep_value ~= nil and sep_value or infer_file_separator(file_path)))
    local raw_file_events, file_error = events_mod.read_file_events(file_path, separator)
    if file_error then
      return nil, file_error
    end
    local file_events = events_mod.normalize_events(raw_file_events)
    local file_validation_error = validate_event_list(file_events, "events file")
    if file_validation_error then
      return nil, file_validation_error
    end
    for _, event in ipairs(file_events) do
      table.insert(events, event)
    end
  end

  local props = {
    "views: [" .. views_js .. "]",
    "events: " .. utils.json_encode(events),
  }

  if cfg.calendars then
    table.insert(props, "calendars: " .. utils.json_encode(normalize_calendars(cfg.calendars)))
  end

  local week_options = {}
  if cfg.weekGridHeight then week_options.gridHeight = tonumber(cfg.weekGridHeight) or utils.normalize_scalar(cfg.weekGridHeight) end
  if cfg.weekNDays then week_options.nDays = tonumber(cfg.weekNDays) or utils.normalize_scalar(cfg.weekNDays) end
  if cfg.weekEventWidth then week_options.eventWidth = tonumber(cfg.weekEventWidth) or utils.normalize_scalar(cfg.weekEventWidth) end
  if cfg.weekEventOverlap ~= nil then week_options.eventOverlap = utils.normalize_scalar(cfg.weekEventOverlap) end
  if cfg.weekGridStep then week_options.gridStep = tonumber(cfg.weekGridStep) or utils.normalize_scalar(cfg.weekGridStep) end
  if cfg.weekTimeAxisFormat then week_options.timeAxisFormatOptions = normalize_object(cfg.weekTimeAxisFormat) end
  if next(week_options) then
    table.insert(props, "weekOptions: " .. utils.json_encode(week_options))
  end

  if cfg.dayBoundariesStart or cfg.dayBoundariesEnd then
    table.insert(props, "dayBoundaries: " .. utils.json_encode({
      start = utils.normalize_scalar(cfg.dayBoundariesStart),
      ["end"] = utils.normalize_scalar(cfg.dayBoundariesEnd),
    }))
  end

  local month_grid_options = {}
  if cfg.monthNEventsPerDay then
    month_grid_options.nEventsPerDay = tonumber(cfg.monthNEventsPerDay) or utils.normalize_scalar(cfg.monthNEventsPerDay)
  end
  if next(month_grid_options) then
    table.insert(props, "monthGridOptions: " .. utils.json_encode(month_grid_options))
  end

  if cfg.locale then table.insert(props, 'locale: "' .. utils.json_escape(utils.to_plain_string(cfg.locale)) .. '"') end
  if cfg.timezone then table.insert(props, 'timezone: "' .. utils.json_escape(utils.to_plain_string(cfg.timezone)) .. '"') end
  if cfg.selectedDate then table.insert(props, 'selectedDate: "' .. utils.json_escape(utils.to_plain_string(cfg.selectedDate)) .. '"') end
  if cfg.defaultView then table.insert(props, 'defaultView: "' .. utils.json_escape(utils.to_plain_string(cfg.defaultView)) .. '"') end
  if cfg.minDate then table.insert(props, 'minDate: "' .. utils.json_escape(utils.to_plain_string(cfg.minDate)) .. '"') end
  if cfg.maxDate then table.insert(props, 'maxDate: "' .. utils.json_escape(utils.to_plain_string(cfg.maxDate)) .. '"') end

  local first_day = cfg.firstDayOfWeek and tonumber(cfg.firstDayOfWeek) or nil
  if first_day then table.insert(props, "firstDayOfWeek: " .. first_day) end

  local is_dark = utils.parse_boolean(cfg.isDark)
  if is_dark ~= nil then table.insert(props, "isDark: " .. tostring(is_dark)) end

  local show_week_numbers = utils.parse_boolean(cfg.showWeekNumbers)
  if show_week_numbers ~= nil then table.insert(props, "showWeekNumbers: " .. tostring(show_week_numbers)) end

  local is_responsive = utils.parse_boolean(cfg.isResponsive)
  if is_responsive ~= nil then table.insert(props, "isResponsive: " .. tostring(is_responsive)) end

  local skip_validation = utils.parse_boolean(cfg.skipValidation)
  if skip_validation ~= nil then table.insert(props, "skipValidation: " .. tostring(skip_validation)) end

  return props, nil
end

return M
