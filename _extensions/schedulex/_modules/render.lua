--- @module render
--- @license MIT
--- Rendering helpers for Schedule-X shortcode outputs.

local function load_module(path)
  return require(quarto.utils.resolve_path(path):gsub("%.lua$", ""))
end

local utils = load_module("_modules/utils.lua")

local M = {}

--- Return true when the configured views include a time-grid view.
--- @param views any
--- @return boolean
local function has_time_grid_view(views)
  if type(views) == "string" then
    for value in views:gmatch("[^,]+") do
      local view = value:match("^%s*(.-)%s*$")
      if view == "week" or view == "day" then
        return true
      end
    end
    return false
  end

  if type(views) == "table" then
    for _, value in ipairs(views) do
      local view = utils.to_plain_string(value)
      if view == "week" or view == "day" then
        return true
      end
    end
  end

  return views == nil
end

--- Calculate displayed hours for week/day views based on configured boundaries.
--- @param cfg table
--- @return number
local function time_grid_hours(cfg)
  local function hour_from_boundary(value, fallback)
    if not value then
      return fallback
    end

    local hour = tostring(value):match("^(%d%d):%d%d$")
    return tonumber(hour) or fallback
  end

  local start_hour = hour_from_boundary(cfg.dayBoundariesStart, 0)
  local end_hour = hour_from_boundary(cfg.dayBoundariesEnd, 0)

  if start_hour == end_hour then
    return 24
  end
  if end_hour < start_hour then
    return (24 - start_hour) + end_hour
  end

  return end_hour - start_hour
end

--- Emit an extension error in the current output format.
--- @param msg string
--- @param format string
--- @return pandoc.RawInline|pandoc.Strong
function M.error_inline(msg, format)
  if format == "html" then
    return pandoc.RawInline(
      "html",
      '<span class="schedulex-error" style="color:red;"><strong>Schedule-X Error:</strong> ' .. utils.escape_html_attr(msg) .. "</span>"
    )
  end

  return pandoc.Strong({ pandoc.Str("Schedule-X Error: " .. msg) })
end

--- Emit a block-level extension error in the current output format.
--- @param msg string
--- @param format string
--- @return pandoc.RawBlock|pandoc.Strong
function M.error_block(msg, format)
  if format == "html" then
    return pandoc.RawBlock(
      "html",
      '<div class="schedulex-error" style="padding: 0.75rem 1rem; border: 1px solid #f5c6cb; border-radius: 6px; color: #721c24; background: #f8d7da;"><strong>Schedule-X Error:</strong> ' .. utils.escape_html_attr(msg) .. "</div>"
    )
  end

  return pandoc.Strong({ pandoc.Str("Schedule-X Error: " .. msg) })
end

--- Render one Schedule-X calendar block and init script.
--- @param widget_id string
--- @param props table
--- @param cfg table
--- @return pandoc.RawBlock
function M.render_calendar(widget_id, props, cfg)
  local style_parts = {}
  local class_names = { "schedulex-container", "quarto-schedulex" }

  local show_toolbar = utils.parse_boolean(cfg.toolbar)
  if show_toolbar == false then
    table.insert(class_names, "schedulex-toolbar-hidden")
  end

  local tooltip_enabled = utils.parse_boolean(cfg.tooltip)
  if tooltip_enabled == nil then
    tooltip_enabled = true
  end

  local dim_past_events = utils.parse_boolean(cfg.dimPastEvents)
  if dim_past_events == nil then
    dim_past_events = true
  end

  if tooltip_enabled then
    table.insert(class_names, "schedulex-tooltip-enabled")
  else
    table.insert(class_names, "schedulex-tooltip-disabled")
  end

  if cfg.width then
    table.insert(style_parts, "width: " .. utils.escape_html_attr(cfg.width))
  end
  if cfg.height then
    local height_value = utils.escape_html_attr(cfg.height)
    table.insert(style_parts, "height: " .. height_value)
    -- Override default stylesheet cap (max-height: 90vh) when user sets an explicit height.
    table.insert(style_parts, "max-height: " .. height_value)
  end

  if has_time_grid_view(cfg.views) then
    local grid_height = tonumber(cfg.weekGridHeight) or 2500
    local hours = time_grid_hours(cfg)
    local pixels_per_hour = grid_height / hours
    table.insert(style_parts, string.format("--sx-week-grid-height: %.6fpx", grid_height))
    table.insert(style_parts, string.format("--sx-week-grid-hour-height: %.6fpx", pixels_per_hour))
  end

  local id_attr = utils.escape_html_attr(widget_id)
  local style_attr = ""
  if #style_parts > 0 then
    style_attr = ' style="' .. table.concat(style_parts, "; ") .. ';"'
  end
  local html = '<div id="' .. id_attr .. '" class="' .. table.concat(class_names, " ") .. '"' .. style_attr .. '></div>'
  html = html .. '<script type="text/javascript">\n'
  html = html .. 'setTimeout(function() {\n'
  html = html .. '  if (window.SXCalendar) {\n'
  html = html .. '    const { createCalendar } = window.SXCalendar;\n'
  html = html .. '    const plugins = [];\n'
  html = html .. '    if (window.SXCurrentTime && window.SXCurrentTime.createCurrentTimePlugin) {\n'
  html = html .. '      plugins.push(window.SXCurrentTime.createCurrentTimePlugin());\n'
  html = html .. '    }\n'
  if tooltip_enabled then
    html = html .. '    if (window.SXEventModal && window.SXEventModal.createEventModalPlugin) {\n'
    html = html .. '      plugins.push(window.SXEventModal.createEventModalPlugin());\n'
    html = html .. '    }\n'
  end
  html = html .. '    const config = {\n'
  html = html .. '      ' .. table.concat(props, ',\n      ') .. '\n'
  html = html .. '    };\n'
  html = html .. '    const calendarElement = document.getElementById("' .. id_attr .. '");\n'
  html = html .. '    createCalendar(config, plugins).render(calendarElement);\n'
  if tooltip_enabled then
    html = html .. '    if (window.SchedulexRuntime && window.SchedulexRuntime.setupEventModalEnhancements) {\n'
    html = html .. '      window.SchedulexRuntime.setupEventModalEnhancements(calendarElement, config);\n'
    html = html .. '    }\n'
  end
  if dim_past_events then
    html = html .. '    if (window.SchedulexRuntime && window.SchedulexRuntime.setupPastEventDimming) {\n'
    html = html .. '      window.SchedulexRuntime.setupPastEventDimming(calendarElement, config);\n'
    html = html .. '    }\n'
  end
  html = html .. '  }\n'
  html = html .. '}, 200);\n'
  html = html .. '</script>\n'

  return pandoc.RawBlock("html", html)
end

return M
