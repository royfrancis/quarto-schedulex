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
  schedulex-runtime.js           # Mounts the calendars: theme, colors, dimming, popup border and errors
  README.md                      # This file
  _modules/
    config.lua                   # Config merge, checks and transformation to Schedule-X config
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
4. Browser executes the inline script, which calls `window.QuartoSchedulex.mount(id, config, options)`
5. The calendar is rendered once its element is visible, so calendars on hidden slides and tabs get the right layout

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

Converts mixed input (YAML + shortcode kwargs) into a config table for Schedule-X.

Main behaviors:

- kebab-case to camelCase normalization
- named YAML config + inline overrides merge
- checks view names, dates and day boundaries, and returns an error message for invalid values
- transforms calendars to Schedule-X schema (`colorName`, `lightColors`, `darkColors`), and fills in missing light or dark colors
- builds `weekOptions`, `monthGridOptions`, `dayBoundaries`
- parses inline `events` from YAML tables or JSON strings and merges them with optional delimited file events
- leaves `isDark` out when `is-dark` is not set, so that the runtime follows the page

## `_modules/events.lua`

Event parsing and normalization.

- supports escaped separators (`\\t`, `\\n`, `\\r`)
- reads delimited file with header row
- converts event keys from kebab-case to camelCase
- recursively normalizes nested objects/arrays/scalars

## `_modules/render.lua`

Renders output HTML/JS.

- renders `<div class="quarto-schedulex" id="...">`
- adds `quarto-schedulex-toolbar-hidden` when `toolbar: false`
- adds tooltip state class to control event cursor affordance
- applies inline width/height style, defaulting to `width: 100%` and `height: 800px`
- emits delayed init script (`setTimeout(..., 200)`) that mounts the calendar
- emits an error box for invalid shortcode usage

## `schedulex-runtime.js`

Browser-side logic, exposed as `window.QuartoSchedulex.mount(id, settings, options)`.

- `settings` is the Schedule-X config, with view names instead of view objects. `options` has `tooltip` and `dimPastEvents`
- maps view names to `createViewWeek()`, `createViewDay()`, `createViewMonthGrid()` and `createViewMonthAgenda()`
- waits until the element is visible
- follows the light and dark mode of the page when `isDark` is not set
- adds the element id to color names, because Schedule-X stores them as CSS variables for the whole page
- enables the current-time plugin, and the event-modal plugin when `tooltip` is on
- colors the border of the event modal
- dims past events, also after the view changes
- shows errors from Schedule-X in the page
- returns a function that destroys the calendar. Call it before removing the element, otherwise other calendars on the page can stop working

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
- small changes to the Schedule-X theme: lighter lines, and a gap around events
- error box for light and dark pages
- overrides default event-modal spacing, border, overflow, and type scale
- container rounding and clipping
- small-screen height adjustment
- spacing between adjacent calendars

## `schedulex-revealjs.css`

RevealJS-specific sizing.

- uses viewport-relative heights (`60vh`, `max-height: 70vh`)
- centers calendar area inside slides

## JS libraries, versions, and links

The extension ships vendored UMD assets in `assets/`. Changes to the look are in `schedulex.css`, so they aren't lost when the files are updated.

One file is changed: in `sx-calendar.umd.js`, `getWeekNumber()` returns ISO week numbers. The original counts the week with 1 January as week 1, so its numbers are one too high in years such as 2027 and 2028. Copy the function to the new file when updating Schedule-X.

| Asset | Package | Version |
|---|---|---|
| `sx-calendar.umd.js` | [`@schedule-x/calendar`](https://schedule-x.dev/docs/calendar) | 2.36.0 |
| `sx-current-time.umd.js` | [`@schedule-x/current-time`](https://schedule-x.dev/docs/calendar/plugins/current-time) | 2.36.0 |
| `sx-event-modal.umd.js` | [`@schedule-x/event-modal`](https://schedule-x.dev/docs/calendar/plugins/event-modal) | 2.36.0 |
| `sx-theme-default.css` | [`@schedule-x/theme-default`](https://schedule-x.dev/docs/calendar/theme) | 2.36.0 |
| `preact.min.js`, `hooks.umd.js`, `jsxRuntime.umd.js`, `compat.umd.js` | [`preact`](https://preactjs.com/) | 10.23.2 |
| `signals-core.min.js` | [`@preact/signals-core`](https://preactjs.com/guide/v10/signals/) | 1.8.0 |
| `signals.min.js` | [`@preact/signals`](https://preactjs.com/guide/v10/signals/) | 1.3.0 |

`@preact/signals` stays at 1.3.0. With 2.0.2 and these versions of the other files, calendars didn't update: month views were empty, and the month name and hours were missing.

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
- the list view

Extension-specific display option:

- `toolbar`: boolean, defaults to `true`; when `false`, the rendered widget hides the Schedule-X header controls and shows only the calendar view
- `tooltip`: boolean, defaults to `true`; when `false`, the event modal plugin is disabled and event cards use a normal cursor
- `dim-past-events`: boolean, defaults to `true`; when `false`, past-event opacity dimming is disabled

## Developer update checklist

When updating vendored JS/CSS libraries:

1. Replace files under `assets/`, and copy the changed `getWeekNumber()` to the new `sx-calendar.umd.js`.
2. Verify global names still match runtime assumptions:
   - `window.SXCalendar`
   - `window.SXCurrentTime`
   - `window.SXEventModal`
3. Re-check dependency order in `_extension.yml` and `dependencies.lua`.
4. Re-render the pages and check them in the browser (`test-inline.qmd`, `test-yaml.qmd`, `usage.qmd`, `revealjs.qmd`).
5. Update this file with verified versions/links.

## Useful upstream docs

- Schedule-X calendar docs: https://schedule-x.dev/docs/calendar
- Configuration: https://schedule-x.dev/docs/calendar/configuration
- Events: https://schedule-x.dev/docs/calendar/events
- Calendars: https://schedule-x.dev/docs/calendar/calendars
- Theme: https://schedule-x.dev/docs/calendar/theme
- Language: https://schedule-x.dev/docs/calendar/language
- Quarto extension docs: https://quarto.org/docs/extensions/
