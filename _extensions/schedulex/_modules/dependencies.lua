--- @module dependencies
--- @license MIT
--- Dependency registration helpers for HTML and RevealJS outputs.

local M = {}

local html_deps_added = false
local revealjs_deps_added = false

--- Register base Schedule-X dependencies once per document.
function M.add_html_once()
  if html_deps_added then
    return
  end

  html_deps_added = true
  quarto.doc.add_html_dependency({
    name = "schedulex-deps",
    version = "1.0.0",
    scripts = {
      "assets/preact.min.js",
      "assets/hooks.umd.js",
      "assets/signals-core.min.js",
      "assets/signals.min.js",
      "assets/jsxRuntime.umd.js",
      "assets/compat.umd.js",
      "assets/sx-calendar.umd.js",
      "assets/sx-current-time.umd.js",
      "assets/sx-event-modal.umd.js",
      "schedulex-runtime.js",
    },
    stylesheets = {
      "assets/sx-theme-default.css",
      "schedulex.css",
    },
  })
end

--- Register RevealJS specific stylesheet once per document.
function M.add_revealjs_once()
  if revealjs_deps_added then
    return
  end

  revealjs_deps_added = true
  M.add_html_once()

  quarto.doc.add_html_dependency({
    name = "schedulex-revealjs",
    version = "1.0.0",
    stylesheets = { "schedulex-revealjs.css" },
  })
end

return M
