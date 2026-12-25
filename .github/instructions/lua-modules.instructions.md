---
description: "Use when editing Lua extension modules: config, events, render, utils, dependencies, or the schedulex shortcode entry point."
applyTo: "_extensions/**/*.lua"
---
# Lua Module Conventions

## Error Handling

Return `value, error_msg` pairs. Callers check error before using value:

```lua
local result, err = some_function(args)
if err then return nil, err end
```

## Structure

- **Guard clauses**: exit early on invalid input — avoid deep nesting.
- **Lazy module loading**: use `load_module()` in the entry point; don't add top-level `require()` calls.
- **Once-per-doc flags**: in `dependencies.lua`, use module-level booleans to prevent duplicate asset registration.

## Naming

- Config keys in YAML/kwargs use **kebab-case** (`day-boundaries-start`).
- Convert to camelCase for JavaScript via `utils.camel_case()`.
- Lua locals use **snake_case**.

## JSON Output

Use `utils.json_encode()` (sorts keys) for deterministic output — do not hand-build JSON strings.

## HTML Safety

Use `utils.escape_html_attr()` for any user-provided value injected into HTML attributes.
