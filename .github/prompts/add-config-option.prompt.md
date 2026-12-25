---
description: "Add a new Schedule-X configuration option to the shortcode extension end-to-end"
agent: "agent"
argument-hint: "option name and behavior, e.g. 'min-date: earliest visible date (YYYY-MM-DD string)'"
---
Add a new Schedule-X configuration option to the quarto-schedulex extension.

The user will provide the option name and expected behavior.

## Steps

1. **config.lua** — Add the option to `resolve_config()` so it is read from YAML metadata and/or shortcode kwargs. Add it to `build_config()` so it is part of the Schedule-X config. Apply any type coercion or validation needed.

2. **render.lua** — If the option affects HTML output (classes, styles, attributes), update `render_calendar()`. If it only affects JS config props, no render changes are needed.

3. **README.md** — Add the option to the appropriate configuration table with Type, Default, and Description columns. Follow the existing kebab-case naming.

4. **test-inline.qmd and test-yaml.qmd** — Add a test of the new option to both pages.

5. **Verify** — Run `quarto render test-inline.qmd` and `quarto render test-yaml.qmd` to confirm no errors.

## Conventions

- YAML/shortcode keys use **kebab-case**; convert to camelCase for JS via `utils.camel_case()`.
- Follow error-first return pattern (`value, err`) in Lua.
- Use `utils.json_encode()` for any JSON output — do not hand-build JSON strings.
- Use `utils.escape_html_attr()` for user values injected into HTML.
