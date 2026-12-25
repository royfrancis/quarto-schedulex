--- @module schedulex
--- @license MIT
--- @author Roy Francis
--- Quarto shortcode extension entrypoint for Schedule-X calendar widgets.

local function load_module(path)
  return require(quarto.utils.resolve_path(path):gsub("%.lua$", ""))
end

local deps = load_module("_modules/dependencies.lua")
local utils = load_module("_modules/utils.lua")
local config_mod = load_module("_modules/config.lua")
local render_mod = load_module("_modules/render.lua")

local id_counts = {}

--- Determine output mode and register dependencies.
--- @return string
local function detect_output_mode()
  if quarto.doc.is_format("revealjs") then
    deps.add_revealjs_once()
    return "html"
  end

  if quarto.doc.is_format("html:js") then
    deps.add_html_once()
    return "html"
  end

  return "fallback"
end

--- Build stable base label for the current shortcode instance.
--- @param args table
--- @param kwargs table
--- @return string|nil, string|nil
local function resolve_label(args, kwargs)
  local kw_label = utils.get_kwarg(kwargs, "label")
  local arg_label = (args and args[1]) and utils.to_plain_string(args[1]) or ""

  if kw_label ~= "" and arg_label ~= "" then
    return nil, "Use either positional label or 'label' kwarg, not both."
  end

  local base = ""
  if kw_label ~= "" then
    base = kw_label
  elseif arg_label ~= "" then
    base = arg_label
  else
    local signature = utils.kwargs_signature(kwargs)
    base = "inline-" .. utils.hash_string(signature)
  end

  if not utils.is_valid_label(base) then
    return nil, string.format("'%s': Label contains invalid characters.", base)
  end

  return base, nil
end

--- Ensure widget ids are unique within one render pass.
--- @param base_id string
--- @return string
local function unique_widget_id(base_id)
  local count = (id_counts[base_id] or 0) + 1
  id_counts[base_id] = count
  if count == 1 then
    return base_id
  end
  return string.format("%s-%d", base_id, count)
end

--- Render one schedulex shortcode instance.
--- @param args table
--- @param kwargs table
--- @param body table
--- @param meta table
--- @return pandoc.RawBlock|pandoc.RawInline|pandoc.Strong|pandoc.Null
local function render_schedulex(args, kwargs, body, meta)
  local format = detect_output_mode()
  if format == "fallback" then
    return pandoc.Null()
  end

  local label, label_error = resolve_label(args, kwargs)
  if label_error then
    return render_mod.error_block(label_error, format)
  end

  local cfg, cfg_error = config_mod.resolve_config(args, kwargs, body, meta)
  if cfg_error then
    return render_mod.error_block(cfg_error, format)
  end

  local config, config_error = config_mod.build_config(cfg)
  if config_error then
    return render_mod.error_block(config_error, format)
  end

  local widget_id = unique_widget_id("schedulex-" .. label)
  return render_mod.render_calendar(widget_id, config, cfg)
end

return {
  schedulex = render_schedulex,
}
