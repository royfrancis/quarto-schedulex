# schedulex extension internals

Developer documentation for the Quarto extension implementation under `_extensions/schedulex`.

## Purpose

This extension exposes a Quarto shortcode `{{< schedulex ... >}}` that renders a Schedule-X calendar in HTML and RevealJS outputs.

Core responsibilities:

- parse shortcode args/kwargs and YAML metadata
- normalize config/events into Schedule-X-compatible JSON
- inject JS/CSS dependencies once per document
- render a container + inline init script per widget instance

## Directory structure

```text
_extensions/schedulex/
  _extension.yml                 # Quarto extension manifest, resources, load order
  schedulex.lua                  # Shortcode entrypoint and orchestration
  schedulex.css                  # Default container styling for HTML output
  schedulex-revealjs.css         # RevealJS-specific sizing/styling
  schedulex-runtime.js           # Runtime helpers for dimming and modal enhancement
  README.md                      # This file
  _modules/
    config.lua                   # Config merge + transformation to Schedule-X props
    dependencies.lua             # add_html_dependency registration helpers
    events.lua                   # Delimited file parsing and event normalization
    render.lua                   # HTML block + JS bootstrap rendering
    utils.lua                    # Shared helpers (JSON, escaping, coercion, labels)
  assets/
    preact.min.js                # Preact runtime (UMD)
    hooks.umd.js                 # Preact hooks (UMD)
    signals-core.min.js          # @preact/signals-core (UMD)
    signals.min.js               # @preact/signals (UMD)
    jsxRuntime.umd.js            # preact/jsx-runtime (UMD)
    compat.umd.js                # preact/compat (UMD)
    sx-calendar.umd.js           # Schedule-X calendar core (UMD)
    sx-current-time.umd.js       # Schedule-X current-time plugin (UMD)
    sx-event-modal.umd.js        # Schedule-X event modal plugin (UMD)
    sx-theme-default.css         # Schedule-X default theme stylesheet
```

## Runtime flow

1. Quarto loads `_extension.yml`.
2. `schedulex.lua` registers `schedulex` shortcode.
3. On shortcode execution:
   - output format is detected (`html`/`revealjs`/fallback)
   - dependencies are registered exactly once
   - config is resolved from named YAML config + inline kwargs
  - event data from `events` (YAML table or inline JSON string) and optional `file` are normalized and merged
   - a unique widget id is generated
   - HTML container + init script is emitted
4. Browser executes inline script and calls:
   - `window.SXCalendar.createCalendar(config).render(element)`

## File-by-file details

## `_extension.yml`

Manifest metadata and extension registration.

- `version`: extension release version (`1.0.0`)
- `quarto-required`: minimum Quarto version (`>=1.4.0`)
- `contributes.shortcodes`: registers `schedulex.lua`
- `contributes.resources`: bundles JS/CSS files in dependency order

Important: resource order matters. Preact-related UMD globals must be loaded before `sx-calendar.umd.js`.

## `schedulex.lua`

Shortcode entrypoint and coordinator.

- resolves modules from `_modules/`
- detects output format and calls dependency registration
- computes stable labels for named/inline usage
- enforces unique DOM ids per render pass
- delegates config assembly to `config.lua`
- delegates rendering to `render.lua`

## `_modules/dependencies.lua`

Dependency registration guard.

- `add_html_once()`: registers base JS + CSS dependency set
- `add_revealjs_once()`: adds RevealJS stylesheet on top of base HTML deps
- uses boolean flags to avoid duplicate dependency injection

## `_modules/config.lua`

Converts mixed input (YAML + shortcode kwargs) into Schedule-X JS config properties.

Main behaviors:

- kebab-case to camelCase normalization
- named YAML config + inline overrides merge
- views mapping:
  - `week` -> `createViewWeek()`
  - `day` -> `createViewDay()`
  - `month-grid` -> `createViewMonthGrid()`
  - `month-agenda` -> `createViewMonthAgenda()`
- transforms calendars to Schedule-X schema (`colorName`, `lightColors`, `darkColors`)
- builds `weekOptions`, `monthGridOptions`, `dayBoundaries`
- parses inline `events` from YAML tables or JSON strings and merges them with optional delimited file events
- JSON-escapes string config values that are inserted into JS literals

## `_modules/events.lua`

Event parsing and normalization.

- supports escaped separators (`\\t`, `\\n`, `\\r`)
- reads delimited file with header row
- converts event keys from kebab-case to camelCase
- recursively normalizes nested objects/arrays/scalars

## `_modules/render.lua`

Renders output HTML/JS.

- renders `<div class="schedulex-container quarto-schedulex" id="...">`
- adds `schedulex-toolbar-hidden` when `toolbar: false`
- adds tooltip state class to control event cursor affordance
- applies inline width/height style, defaulting to `width: 100%` and `height: 800px`
- enables the current-time plugin for all widgets
- conditionally enables event-modal plugin via `tooltip` option (default: enabled)
- augments the default event modal with arbitrary event-property values
- dims past events by comparing event time ranges against current time in calendar timezone (default: enabled)
- emits delayed init script (`setTimeout(..., 200)`) and mounts calendar
- emits inline error markup for invalid shortcode usage

## `schedulex-runtime.js`

Shared browser-side helper logic.

- applies timezone-aware past-event dimming
- augments the default Schedule-X event modal without patching vendored assets
- appends arbitrary event-property values from YAML or delimited files to the modal footer area

## `_modules/utils.lua`

Shared utility layer.

- key conversion (`camel_case`)
- scalar coercion + boolean parsing
- recursive metadata conversion (`meta_to_lua`)
- deterministic JSON encoding (sorted object keys)
- HTML attribute escaping
- deterministic kwargs signature hashing for inline ids
- label validation and kwarg string normalization

## `schedulex.css`

Default visual behavior for HTML output.

- default container size (`width: 100%`, `height: 800px`)
- hides the Schedule-X header when the extension-specific `toolbar` option is `false`
- sets pointer cursor on event cards when tooltips are enabled and normal cursor when disabled
- overrides default event-modal spacing, border, overflow, and type scale
- container rounding and clipping
- small-screen height adjustment
- spacing between adjacent calendars

## `schedulex-revealjs.css`

RevealJS-specific sizing.

- uses viewport-relative heights (`60vh`, `max-height: 70vh`)
- centers calendar area inside slides

## JS libraries, versions, and links

The extension ships vendored UMD assets in `assets/`.

Schedule-X assets are pinned to **v2.2.0**.

| Asset | Upstream package / project | Version in this repo | Evidence | Link |
|---|---|---|---|---|
| `sx-calendar.umd.js` | Schedule-X Calendar (`@schedule-x/calendar`) | `2.2.0` | project pin + vendored file name | https://schedule-x.dev/docs/calendar |
| `sx-current-time.umd.js` | Schedule-X Current Time plugin (`@schedule-x/current-time`) | `2.2.0` | project pin + vendored file name | https://schedule-x.dev/docs/calendar/plugins/current-time |
| `sx-event-modal.umd.js` | Schedule-X Event Modal plugin (`@schedule-x/event-modal`) | `2.2.0` | project pin + vendored file name | https://schedule-x.dev/docs/calendar/plugins/event-modal |
| `sx-theme-default.css` | Schedule-X Theme Default (`@schedule-x/theme-default`) | `2.2.0` | project pin + vendored stylesheet | https://schedule-x.dev/docs/calendar/theme |
| `preact.min.js` | Preact | not embedded in file banner | minified runtime without version comment | https://preactjs.com/ |
| `hooks.umd.js` | preact/hooks | not embedded in file banner | no semver banner in file header | https://preactjs.com/guide/v10/hooks/ |
| `jsxRuntime.umd.js` | preact/jsx-runtime | not embedded in file banner | no semver banner in file header | https://preactjs.com/guide/v10/api-reference/#jsx |
| `compat.umd.js` | preact/compat | exposes React-compat `17.0.2` API version string | `var z="17.0.2"` in bundled file | https://preactjs.com/guide/v10/switching-to-preact/ |
| `signals-core.min.js` | @preact/signals-core | not embedded in file banner | no semver banner in file header | https://preactjs.com/guide/v10/signals/ |
| `signals.min.js` | @preact/signals | not embedded in file banner | no semver banner in file header | https://preactjs.com/guide/v10/signals/ |
| extension manifest | Quarto extension package | `1.0.0` | `_extension.yml` `version` field | https://quarto.org/docs/extensions/ |

Notes:

- The vendored Schedule-X and most Preact UMD files do not expose explicit semver banners in their minified headers.
- Schedule-X source provenance for `2.2.0`: npm-distributed packages (`@schedule-x/calendar`, `@schedule-x/current-time`, `@schedule-x/event-modal`, `@schedule-x/theme-default`) consumed via distribution CDN endpoints (for example `https://cdn.jsdelivr.net/npm/@schedule-x/calendar@2.2.0/...`) and documented at schedule-x.dev.
- If strict dependency provenance is needed, add a lock/manifest file (for example `assets/VERSIONS.md`) when vendoring updates.

## Dependency load order

Declared order in `_extension.yml` and `dependencies.lua`:

1. `preact.min.js`
2. `hooks.umd.js`
3. `signals-core.min.js`
4. `signals.min.js`
5. `jsxRuntime.umd.js`
6. `compat.umd.js`
7. `sx-calendar.umd.js`
8. `sx-current-time.umd.js`
9. `sx-event-modal.umd.js`
10. `schedulex-runtime.js`
11. `sx-theme-default.css`
12. `schedulex.css`
13. `schedulex-revealjs.css` (RevealJS only)

## Supported output formats

- HTML documents: full calendar rendering
- RevealJS: full rendering + RevealJS-specific styles
- non-HTML targets: shortcode returns `pandoc.Null()` (no output)

## Known implementation boundaries

Currently not wired in this extension runtime:

- Schedule-X `callbacks.*` options
- event-level `_options` and `_customContent`

Extension-specific display option:

- `toolbar`: boolean, defaults to `true`; when `false`, the rendered widget hides the Schedule-X header controls and shows only the calendar view
- `tooltip`: boolean, defaults to `true`; when `false`, the event modal plugin is disabled and event cards use a normal cursor
- `dim-past-events`: boolean, defaults to `true`; when `false`, past-event opacity dimming is disabled

## Developer update checklist

When updating vendored JS/CSS libraries:

1. Replace files under `assets/`.
2. Verify global names still match runtime assumptions:
   - `window.SXCalendar`
   - `window.SXEventModal` (if used)
3. Re-check dependency order in `_extension.yml` and `dependencies.lua`.
4. Re-render test docs (`test.qmd`, `usage.qmd`, `revealjs.qmd`).
5. Update this file with verified versions/links.

## Useful upstream docs

- Schedule-X calendar docs: https://schedule-x.dev/docs/calendar
- Configuration: https://schedule-x.dev/docs/calendar/configuration
- Events: https://schedule-x.dev/docs/calendar/events
- Calendars: https://schedule-x.dev/docs/calendar/calendars
- Theme: https://schedule-x.dev/docs/calendar/theme
- Language: https://schedule-x.dev/docs/calendar/language
- Quarto extension docs: https://quarto.org/docs/extensions/
