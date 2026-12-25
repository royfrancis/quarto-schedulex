# Project Guidelines

## Overview

Quarto shortcode extension integrating [Schedule-X](https://schedule-x.dev/) calendar into HTML and RevealJS documents. Pure Lua/JS/CSS — no npm or build tooling.

## Architecture

```
_extensions/schedulex/
├── schedulex.lua          # Shortcode entry point: format detection, label resolution, dispatch
├── _modules/
│   ├── config.lua         # Merges YAML + kwargs, parses events, checks values, builds the Schedule-X config
│   ├── dependencies.lua   # One-time asset registration (JS/CSS) per document
│   ├── events.lua         # RFC 4180 CSV/TSV parser, header normalization, event extraction
│   ├── render.lua         # HTML container + inline <script> generation
│   └── utils.lua          # Case conversion, JSON encoding, HTML escaping, type coercion
├── schedulex-runtime.js   # IIFE: mounts calendars, theme, colors, past-event dimming, errors
├── schedulex.css          # Base styles (container, toolbar, modals, dimming, responsive)
├── schedulex-revealjs.css # RevealJS overrides (scoped to .reveal)
└── assets/                # Vendored Preact + Schedule-X UMD bundles (do not edit, one change is listed in the extension README)
```

- `docs/` is the rendered output directory — do not edit by hand.
- `data/` contains sample CSV/TSV files for the pages, tests and playground. Files named `bad-*` have errors on purpose.

## Code Conventions

### Lua

- **Error-first returns**: functions return `value, error_msg` — check error before using value.
- **Kebab-case config keys** in YAML/shortcode args; converted to camelCase via `utils.camel_case()` for JS.
- **Guard clauses**: exit early on format/config issues; no deep nesting.
- **Lazy module loading**: `load_module()` with path resolution in the entry point.
- **Once-per-doc flags**: module-level booleans in `dependencies.lua` prevent duplicate asset registration.
- **Deterministic JSON**: `utils.json_encode()` sorts keys for stable output.

### JavaScript

- Runtime wrapped in IIFE, exposed via `window.QuartoSchedulex`.
- Calendar init uses `setTimeout(200)` to wait for DOM, then waits until the element is visible.
- Errors from Schedule-X are caught and shown in the page.
- Timezone-aware comparisons via `Intl.DateTimeFormat`.

### CSS

- All extension classes prefixed with `quarto-schedulex`.
- CSS custom properties for runtime sizing (e.g., `--sx-week-grid-height`).
- RevealJS styles scoped to `.reveal .quarto-schedulex`.

## Build and Test

```bash
quarto preview            # Live preview of the doc site
quarto render             # Build all pages to docs/
```

No unit test framework. Regression testing via [test-inline.qmd](../test-inline.qmd) and [test-yaml.qmd](../test-yaml.qmd), which test each config option and the error messages.

## Event Data Format

```
id | title | start | end | [location] | [description] | [calendar-id] | [people] | ...
```

- Dates: `YYYY-MM-DD` (all-day) or `YYYY-MM-DD HH:MM`
- People: comma-separated names; RFC 4180 quoting supported
- Files: CSV (comma default) or TSV (`file-sep="\t"`)

## Key Files for Common Tasks

| Task | Start here |
|------|-----------|
| Add/change shortcode options | `_modules/config.lua` → `resolve_config()`, `build_config()` |
| Change event parsing | `_modules/events.lua` → `read_file_events()`, `normalize_events()` |
| Modify HTML output | `_modules/render.lua` → `render_calendar()` |
| Add JS runtime behavior | `schedulex-runtime.js` |
| Add a dependency | `_modules/dependencies.lua` + `_extension.yml` resources list |
| Style changes | `schedulex.css` (base) or `schedulex-revealjs.css` (slides) |
| Doc site pages | `index.qmd`, `usage.qmd`, `revealjs.qmd`, `playground.qmd`, `test-inline.qmd`, `test-yaml.qmd` |

## Known Issues

See [to-do.txt](../to-do.txt) for open items.
