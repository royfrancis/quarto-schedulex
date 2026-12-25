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

--- Accepted view names.
local VIEWS = { "week", "day", "month-grid", "month-agenda" }

--- Check that a value is a date (YYYY-MM-DD), optionally with a time (HH:MM).
--- @param value any
--- @param allow_time boolean
--- @return boolean
local function is_date(value, allow_time)
  local text = utils.to_plain_string(value)
  local month, day, rest = text:match("^%d%d%d%d%-(%d%d)%-(%d%d)(.*)$")
  if not month then
    return false
  end

  month, day = tonumber(month), tonumber(day)
  if month < 1 or month > 12 or day < 1 or day > 31 then
    return false
  end
  if rest == "" then
    return true
  end

  local hour, minute = rest:match("^ (%d%d):(%d%d)$")
  return allow_time and hour ~= nil and tonumber(hour) < 24 and tonumber(minute) < 60
end

--- Return a number when possible, otherwise the plain value.
--- @param value any
--- @return any
local function to_number(value)
  return tonumber(value) or utils.normalize_scalar(value)
end

--- Decode a JSON object from an inline argument. Tables are returned unchanged.
--- @param value any
--- @param name string
--- @return table|nil, string|nil
local function parse_object(value, name)
  if type(value) == "string" then
    local ok, decoded = pcall(pandoc.json.decode, value, false)
    value = ok and decoded or nil
  end
  if type(value) ~= "table" then
    return nil, string.format("Could not parse %s: expected YAML keys or an inline JSON object.", name)
  end
  return value, nil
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

    for _, key in ipairs({ "start", "end" }) do
      if not is_date(event[key], true) then
        return string.format(
          "Could not parse %s: '%s' of event %d is '%s'. Use YYYY-MM-DD or YYYY-MM-DD HH:MM.",
          source,
          key,
          index,
          utils.to_plain_string(event[key])
        )
      end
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

--- Read the colors of one theme. Missing colors come from the other theme,
--- then from the default event color.
--- @param calendar table
--- @param theme string
--- @param other string
--- @return table
local function theme_colors(calendar, theme, other)
  local function color(name, default)
    return utils.normalize_scalar(calendar[theme .. "-" .. name] or calendar[other .. "-" .. name] or default)
  end

  return {
    main = color("main", "var(--sx-color-primary)"),
    container = color("container", "var(--sx-color-primary-container)"),
    onContainer = color("on-container", "var(--sx-color-on-primary-container)"),
  }
end

--- Normalize calendars metadata to Schedule-X format.
--- @param calendars table
--- @return table
local function normalize_calendars(calendars)
  local normalized = {}
  for calendar_id, calendar in pairs(calendars) do
    if type(calendar) == "table" then
      normalized[calendar_id] = {
        colorName = utils.normalize_scalar(calendar["color-name"] or calendar.colorName or calendar_id),
        lightColors = theme_colors(calendar, "light", "dark"),
        darkColors = theme_colors(calendar, "dark", "light"),
      }
    end
  end

  return normalized
end

--- Check a view name.
--- @param view string
--- @return string|nil
local function validate_view(view)
  for _, name in ipairs(VIEWS) do
    if view == name then
      return nil
    end
  end
  return string.format("Unknown view '%s'. Use one of: %s.", view, table.concat(VIEWS, ", "))
end

--- Read view names from a list or a comma-separated string.
--- @param views any
--- @return table|nil, string|nil
local function parse_views(views)
  local names = {}
  if type(views) == "string" then
    for value in views:gmatch("[^,]+") do
      table.insert(names, value:match("^%s*(.-)%s*$"))
    end
  elseif type(views) == "table" then
    for _, value in ipairs(views) do
      table.insert(names, utils.to_plain_string(value))
    end
  end

  local result = {}
  for _, name in ipairs(names) do
    if name ~= "" then
      local view_error = validate_view(name)
      if view_error then
        return nil, view_error
      end
      table.insert(result, name)
    end
  end

  if #result == 0 then
    result = { "week" }
  end
  return result, nil
end

--- Resolve merged config from YAML metadata and shortcode kwargs.
--- @param args table
--- @param kwargs table
--- @param body table
--- @param meta table
--- @return table|nil, string|nil
function M.resolve_config(args, kwargs, body, meta)
  local cfg_name = (args and args[1]) and utils.to_plain_string(args[1]) or nil
  local meta_source = (type(meta) == "table" and meta.schedulex and meta) or (type(body) == "table" and body.schedulex and body) or {}
  local meta_sx = utils.meta_to_lua(meta_source.schedulex or {})
  if cfg_name and not meta_sx[cfg_name] and next(kwargs) == nil then
    return nil, string.format("Could not find '%s' under 'schedulex' in the YAML metadata.", cfg_name)
  end
  local yaml_cfg = (cfg_name and meta_sx[cfg_name]) or {}

  local cfg = {}
  for key, value in pairs(yaml_cfg) do
    cfg[utils.camel_case(key)] = utils.meta_to_lua(value)
  end
  for key, value in pairs(kwargs) do
    cfg[utils.camel_case(key)] = utils.meta_to_lua(value)
  end

  return cfg, nil
end

--- Build the Schedule-X config that is passed to the browser as JSON.
--- @param cfg table
--- @return table|nil, string|nil
function M.build_config(cfg)
  local config = {}

  local views, views_error = parse_views(cfg.views)
  if views_error then
    return nil, views_error
  end
  config.views = views

  if cfg.defaultView then
    local default_view = utils.to_plain_string(cfg.defaultView)
    local view_error = validate_view(default_view)
    if view_error then
      return nil, view_error
    end
    config.defaultView = default_view
  end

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
    local file_validation_error = validate_event_list(file_events, string.format("events file '%s'", file_path))
    if file_validation_error then
      return nil, file_validation_error
    end
    for _, event in ipairs(file_events) do
      table.insert(events, event)
    end
  end
  config.events = events

  if cfg.calendars then
    local calendars, calendars_error = parse_object(cfg.calendars, "calendars")
    if calendars_error then
      return nil, calendars_error
    end
    config.calendars = normalize_calendars(calendars)
  end

  local week_options = {}
  if cfg.weekGridHeight then week_options.gridHeight = to_number(cfg.weekGridHeight) end
  if cfg.weekNDays then week_options.nDays = to_number(cfg.weekNDays) end
  if cfg.weekEventWidth then week_options.eventWidth = to_number(cfg.weekEventWidth) end
  if cfg.weekGridStep then week_options.gridStep = to_number(cfg.weekGridStep) end
  week_options.eventOverlap = utils.parse_boolean(cfg.weekEventOverlap)
  if cfg.weekTimeAxisFormat then
    local axis_format, axis_error = parse_object(cfg.weekTimeAxisFormat, "week-time-axis-format")
    if axis_error then
      return nil, axis_error
    end
    week_options.timeAxisFormatOptions = normalize_object(axis_format)
  end
  if next(week_options) then
    config.weekOptions = week_options
  end

  if cfg.dayBoundariesStart or cfg.dayBoundariesEnd then
    local boundaries = {}
    for key, value in pairs({ start = cfg.dayBoundariesStart or "00:00", ["end"] = cfg.dayBoundariesEnd or "00:00" }) do
      local text = utils.to_plain_string(value)
      local hour = tonumber(text:match("^(%d%d):00$"))
      if not hour or hour > 23 then
        return nil, string.format("day-boundaries-%s is '%s'. Use a full hour, such as 08:00.", key, text)
      end
      boundaries[key] = text
    end
    config.dayBoundaries = boundaries
  end

  if cfg.monthNEventsPerDay then
    config.monthGridOptions = { nEventsPerDay = to_number(cfg.monthNEventsPerDay) }
  end

  for name, value in pairs({ ["selected-date"] = cfg.selectedDate, ["min-date"] = cfg.minDate, ["max-date"] = cfg.maxDate }) do
    if not is_date(value, false) then
      return nil, string.format("%s is '%s'. Use the format YYYY-MM-DD.", name, utils.to_plain_string(value))
    end
    config[utils.camel_case(name)] = utils.to_plain_string(value)
  end

  if cfg.locale then config.locale = utils.to_plain_string(cfg.locale) end
  if cfg.timezone then config.timezone = utils.to_plain_string(cfg.timezone) end

  -- Schedule-X counts from 0 (Sunday) to 6 (Saturday)
  local first_day = tonumber(cfg.firstDayOfWeek)
  if first_day then config.firstDayOfWeek = first_day == 7 and 0 or first_day end

  config.isDark = utils.parse_boolean(cfg.isDark)
  config.showWeekNumbers = utils.parse_boolean(cfg.showWeekNumbers)
  config.isResponsive = utils.parse_boolean(cfg.isResponsive)
  config.skipValidation = utils.parse_boolean(cfg.skipValidation)

  return config, nil
end

return M
