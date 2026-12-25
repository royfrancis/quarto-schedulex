--- @module render
--- @license MIT
--- Rendering helpers for Schedule-X shortcode outputs.

local function load_module(path)
  return require(quarto.utils.resolve_path(path):gsub("%.lua$", ""))
end

local utils = load_module("_modules/utils.lua")

local M = {}

--- Return true when the views include a time-grid view.
--- @param views table
--- @return boolean
local function has_time_grid_view(views)
  for _, view in ipairs(views) do
    if view == "week" or view == "day" then
      return true
    end
  end
  return false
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

--- Emit a block-level extension error in the current output format.
--- @param msg string
--- @param format string
--- @return pandoc.RawBlock|pandoc.Strong
function M.error_block(msg, format)
  if format == "html" then
    return pandoc.RawBlock(
      "html",
      '<div class="quarto-schedulex-error"><strong>Schedule-X Error:</strong> ' .. utils.escape_html_attr(msg) .. "</div>"
    )
  end

  return pandoc.Strong({ pandoc.Str("Schedule-X Error: " .. msg) })
end

--- Render one Schedule-X calendar block and init script.
--- @param widget_id string
--- @param config table
--- @param cfg table
--- @return pandoc.RawBlock
function M.render_calendar(widget_id, config, cfg)
  local style_parts = {}
  local class_names = { "quarto-schedulex" }

  if utils.parse_boolean(cfg.toolbar) == false then
    table.insert(class_names, "quarto-schedulex-toolbar-hidden")
  end

  local tooltip = utils.parse_boolean(cfg.tooltip) ~= false
  table.insert(class_names, tooltip and "quarto-schedulex-tooltip-enabled" or "quarto-schedulex-tooltip-disabled")

  if cfg.width then
    table.insert(style_parts, "width: " .. utils.escape_html_attr(utils.to_plain_string(cfg.width)))
  end
  if cfg.height then
    local height_value = utils.escape_html_attr(utils.to_plain_string(cfg.height))
    table.insert(style_parts, "height: " .. height_value)
    -- Override default stylesheet cap (max-height: 90vh) when user sets an explicit height.
    table.insert(style_parts, "max-height: " .. height_value)
  end

  if has_time_grid_view(config.views) then
    local grid_height = tonumber(cfg.weekGridHeight) or 2500
    table.insert(style_parts, string.format("--sx-week-grid-height: %.6fpx", grid_height))
    table.insert(style_parts, string.format("--sx-week-grid-hour-height: %.6fpx", grid_height / time_grid_hours(cfg)))
  end

  local style_attr = ""
  if #style_parts > 0 then
    style_attr = ' style="' .. table.concat(style_parts, "; ") .. ';"'
  end

  local options = {
    tooltip = tooltip,
    dimPastEvents = utils.parse_boolean(cfg.dimPastEvents) ~= false,
  }

  return pandoc.RawBlock("html", string.format(
    '<div id="%s" class="%s"%s></div><script type="text/javascript">\n'
      .. "setTimeout(function() {\n"
      .. "  window.QuartoSchedulex.mount(%s, %s, %s);\n"
      .. "}, 200);\n"
      .. "</script>\n",
    utils.escape_html_attr(widget_id),
    table.concat(class_names, " "),
    style_attr,
    utils.json_encode(widget_id),
    utils.json_encode(config),
    utils.json_encode(options)
  ))
end

return M
