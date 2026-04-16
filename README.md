# schedulex ![build](https://github.com/royfrancis/quarto-schedulex/workflows/deploy/badge.svg)

A [Quarto](https://quarto.org/) extension that integrates the [Schedule-X](https://schedule-x.dev/) calendar library into Quarto documents. Create interactive calendar widgets in HTML documents with flexible configuration options.

## Installation

Install the extension into your Quarto project:

```bash
quarto add royfrancis/quarto-schedulex
```

This will create an `_extensions/schedulex/` folder in your project with all necessary files.

## Quick Start

### Basic Example: YAML Configuration

Add schedule-x settings to your document's YAML front matter:

```yaml
---
title: My Document
schedulex:
  calendar-1:
    views: ["week", "day"]
    events:
      - id: 1
        title: "Team Standup"
        start: "2024-01-15 09:00"
        end: "2024-01-15 09:30"
      - id: 2
        title: "Lunch"
        start: "2024-01-15 12:00"
        end: "2024-01-15 13:00"
---
```

Then use the shortcode to render the calendar:

```
{{< schedulex calendar-1 >}}
```

### Inline Parameters

Specify all parameters directly in the shortcode:

```
{{< schedulex views="week,day,month-grid" default-view="day" locale="en-US" timezone="America/New_York" selected-date="2024-01-16" day-boundaries-start="08:00" day-boundaries-end="18:00" week-grid-height="1800" height="600px" events='[{"id":"inline-1","title":"Planning Session","start":"2024-01-16 09:00","end":"2024-01-16 10:30"},{"id":"inline-2","title":"Design Review","start":"2024-01-16 11:00","end":"2024-01-16 12:00"}]' >}}
```

### Load Events from File

Use a delimited text file to provide events:

```
{{< schedulex file="events.tsv" file-sep="\t" >}}
```

**events.tsv:**
```
id	title	start	end	location
1	Meeting	2024-01-15 10:00	2024-01-15 11:00	Room A
2	Lunch	2024-01-15 12:00	2024-01-15 13:00	Cafeteria
```

### Combining YAML and File-Based Events

```yaml
schedulex:
  calendar-1:
    views: ["week"]
    file: "events.tsv"
    file-sep: "\t"
    events:
      - id: 100
        title: "Emergency Meeting"
        start: "2024-01-15 16:00"
        end: "2024-01-15 17:00"
```

Events from the file are merged with inline YAML events.

## Configuration Settings

All configuration options use **kebab-case** in YAML front matter (e.g., `first-day-of-week`). Inline shortcode parameters accept both kebab-case and camelCase. See the [Schedule-X configuration reference](https://schedule-x.dev/docs/calendar/configuration) for full upstream details.

Version coverage note: the tables in this README describe what this extension wires from Schedule-X **v2.2.0**. Upstream v2.2.0 supports additional capabilities that are intentionally not exposed here yet (see Current Support Notes).

### Views

See [Schedule-X Views documentation](https://schedule-x.dev/docs/calendar/views) for details on each view type.

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **views** | string array | `["week"]` | Views to enable. Accepted: `"week"`, `"day"`, `"month-grid"`, `"month-agenda"`. |
| **default-view** | string | first in `views` | Which view to display on initial render. |

### Localization & Timezone

See [Language documentation](https://schedule-x.dev/docs/calendar/language) for the full list of supported locale codes.

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **locale** | string | `"en-US"` | Display language. See [supported locales](https://schedule-x.dev/docs/calendar/language). |
| **timezone** | string | `"UTC"` | Display timezone. Any [IANA timezone](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones) string (e.g. `"America/New_York"`, `"Europe/Berlin"`). |
| **first-day-of-week** | number | `1` (Monday) | First day of the week. `1`=Monday, `2`=Tuesday, …, `7`=Sunday. |

### Display Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **is-dark** | boolean | `false` | Enable dark mode. See [Theme documentation](https://schedule-x.dev/docs/calendar/theme). |
| **show-week-numbers** | boolean | `false` | Display week numbers. Calculated per `first-day-of-week`; not strict ISO 8601. |
| **is-responsive** | boolean | `true` | Automatically switch to a compact view when the calendar width falls below a breakpoint. |
| **skip-validation** | boolean | `false` | Skip event validation on initialisation. Improves performance when loading many events. |

These are extension-specific options that control the rendered calendar container. They are not part of the Schedule-X configuration.

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **height** | string | `"800px"` | CSS height of the calendar container (e.g. `"600px"`, `"80vh"`). |
| **width** | string | `"100%"` | CSS width of the calendar container. |
| **toolbar** | boolean | `true` | Extension-specific option that shows or hides the Schedule-X calendar header. Set to `false` to hide the Today button, previous/next navigation, date picker, and view controls so only the calendar view is shown. |
| **tooltip** | boolean | `true` | Extension-specific option controlling event-modal tooltips. When `true`, clicking events opens the modal and event cards use a pointer cursor. When `false`, the event modal plugin is disabled and event cards use a normal cursor. |
| **dim-past-events** | boolean | `true` | Extension-specific option that dims completed events to `opacity: 0.5` using calendar timezone-aware current time comparison. Events overlapping the current time are not dimmed. Set to `false` to disable dimming. |

### Date Range

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **selected-date** | string `"YYYY-MM-DD"` | current date | Initial date to display. |
| **min-date** | string `"YYYY-MM-DD"` | none | Earliest navigable date. |
| **max-date** | string `"YYYY-MM-DD"` | none | Latest navigable date. |

### Day Boundaries

Controls which hours are visible in week and day views. Only full hours are accepted (e.g. `"06:00"`, not `"06:30"`). A "hybrid" day spanning midnight is supported by setting `end` earlier than `start` (e.g. `start: "06:00"`, `end: "03:00"` means each day starts at 6 am and ends at 3 am the following day).

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **day-boundaries-start** | string `"HH:MM"` | `"00:00"` | Start of the displayed time range. |
| **day-boundaries-end** | string `"HH:MM"` | `"00:00"` | End of the displayed time range. |

### Week View Options

See [Schedule-X configuration reference](https://schedule-x.dev/docs/calendar/configuration) for upstream details.

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **week-grid-height** | number | `2500` | Total height in pixels of the week/day time grid. |
| **week-n-days** | number | `7` | Number of days to display in week view. |
| **week-event-width** | number | `95` | Width of event elements as a percentage of their column. |
| **week-event-overlap** | boolean | `true` | Allow concurrent events to overlap. Set to `false` to stack them. |
| **week-grid-step** | number | `60` | Time grid granularity in minutes. Accepted: `15`, `30`, `60`, `120`, `180`. |
| **week-time-axis-format** | object | `{ hour: "numeric" }` | [`Intl.DateTimeFormatOptions`](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Intl/DateTimeFormat) for the time axis labels. Example: `{ hour: "2-digit", minute: "2-digit" }`. |

### Month View Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **month-n-events-per-day** | number | `8` | Maximum events shown in a day cell before a "+ N more" button appears. |

## Events

See [Events documentation](https://schedule-x.dev/docs/calendar/events) for the full upstream property reference.

### Event Properties

| Property | Type | Required | Description |
|----------|------|----------|-----------|
| **id** | string or number | ✓ | Unique event identifier. |
| **start** | string | ✓ | Start date/time. See Date Format below. |
| **end** | string | ✓ | End date/time. See Date Format below. |
| **title** | string | | Event title. |
| **description** | string | | Event description. |
| **location** | string | | Event location. |
| **people** | string array | | Names of participants. |
| **calendar-id** | string | | Calendar category ID. Must match a key defined in `calendars`. |

> **Note:** The upstream `_options` (per-event drag/resize config) and `_customContent` (custom HTML rendering) properties are not supported in this shortcode extension.

When `tooltip: true`, arbitrary extra event properties are shown at the bottom of the default event modal as values only. This applies to both YAML-defined fields and additional columns from delimited event files.

### Date Format

- **Full-day events**: `"YYYY-MM-DD"` (e.g., `"2024-01-15"`)
- **Timed events**: `"YYYY-MM-DD HH:MM"` (e.g., `"2024-01-15 14:30"`)

### YAML Example

```yaml
schedulex:
  calendar-1:
    events:
      - id: 1
        title: "Conference"
        start: "2024-01-20"
        end: "2024-01-22"
        location: "San Francisco"
        description: "Annual tech conference"
        people: ["Alice", "Bob"]
        calendar-id: "work"
      - id: 2
        title: "Lunch"
        start: "2024-01-15 12:00"
        end: "2024-01-15 13:00"
```

### Inline JSON Events Example

```text
{{< schedulex views="week" selected-date="2024-01-16" events='[{"id":1,"title":"Planning","start":"2024-01-16 09:00","end":"2024-01-16 10:30"},{"id":2,"title":"Client Call","start":"2024-01-16 14:00","end":"2024-01-16 15:00"}]' >}}
```

Use single quotes around the JSON payload and double quotes inside the JSON object keys and values.

### Text File Format

Delimiter-separated file (default: tab). First row is header, subsequent rows are events.

**events.tsv:**
```
id	title	start	end	location	calendar-id
1	Meeting	2024-01-15 10:00	2024-01-15 11:00	Room A	work
2	Breakfast	2024-01-15 08:00	2024-01-15 09:00	Cafeteria	personal
```

Use `file: "filename.txt"` and `file-sep: "\t"` (or `","`, `";"`, etc.) in YAML.

#### TSV Header Rules And Edge Cases

- Make sure the file has a complete header row and includes at least `id`, `start`, and `end`.
- Column order does not matter. Rows are mapped by header name, so `id`, `start`, `end`, `title`, and other fields can appear in any order.
- Additional columns are preserved and passed through as extra event properties. Known Schedule-X fields such as `description`, `location`, `people`, and `calendar-id` will work; unknown fields are usually ignored by Schedule-X.
- `people` is always emitted as an array. For delimited files, comma splitting is enabled only when all non-empty `people` cells are quoted (for example, `"Alice,Bob"`). If quoting is mixed across rows, each `people` cell is treated as a single person value.
- When `tooltip: true`, those additional columns are also shown at the bottom of the default event modal as unlabeled values.
- Empty cell values are skipped and are not included in the event object.
- A header row is required. If the header row is missing, the first data row is treated as headers, which means that first event is lost and later rows get incorrect property names.
- Blank or duplicate header names are not validated. Blank header cells produce unusable property keys, and duplicate header names can overwrite earlier values in the same row.

## Calendars (Categories)

Group events into named calendars with custom colors:

```yaml
schedulex:
  calendar-1:
    views: ["week"]
    calendars:
      personal:
        color-name: "personal"
        light-main: "#f9d71c"
        light-container: "#fff5aa"
        light-on-container: "#594800"
        dark-main: "#fff5c0"
        dark-container: "#a29742"
        dark-on-container: "#fff5de"
      work:
        color-name: "work"
        light-main: "#f91c45"
        light-container: "#ffd2dc"
        light-on-container: "#59000d"
        dark-main: "#ffc0cc"
        dark-container: "#a24258"
        dark-on-container: "#ffdee6"
    events:
      - id: 1
        title: "Team Standup"
        start: "2024-01-15 09:00"
        end: "2024-01-15 09:30"
        calendar-id: "work"
      - id: 2
        title: "Gym"
        start: "2024-01-15 17:00"
        end: "2024-01-15 18:00"
        calendar-id: "personal"
```

> **Important:** Every `calendar-id` value used in event data must have a matching key defined in the `calendars` config. Schedule-X silently suppresses any event whose `calendar-id` does not match a defined calendar — those events will not appear in the widget. Events without a `calendar-id` are always rendered using the default color and are not affected by this requirement.

### Color Properties

Each named calendar accepts the following color properties. See [Calendars documentation](https://schedule-x.dev/docs/calendar/calendars) for further details. Light and dark colors are only required if you use both modes.

| Property | Description |
|----------|-------------|
| **color-name** | Internal identifier for the calendar category. Must use only lowercase characters. Used internally as a CSS custom property name. |
| **light-main** | Main accent color in light mode (event dot, selected date highlight). |
| **light-container** | Background fill of event chips in light mode. |
| **light-on-container** | Text color on event chips in light mode. |
| **dark-main** | Main accent color in dark mode. |
| **dark-container** | Background fill of event chips in dark mode. |
| **dark-on-container** | Text color on event chips in dark mode. |

## Theme

Schedule-X ships with a default theme (`sx-theme-default.css`), which is automatically bundled with the extension. See the [Theme documentation](https://schedule-x.dev/docs/calendar/theme) for full details.

### CSS Variable Customization

The default theme is built on CSS custom properties. Override any of the following variables to adjust the colour palette:

```css
:root {
  --sx-color-primary: #6750a4;
  --sx-color-on-primary: #fff;
  --sx-color-primary-container: #eaddff;
  --sx-color-on-primary-container: #21005e;
  --sx-color-secondary: #625b71;
  --sx-color-on-secondary: #fff;
  --sx-color-secondary-container: #e8def8;
  --sx-color-on-secondary-container: #1e192b;
  --sx-color-surface: #fef7ff;
  --sx-color-on-surface: #1c1b1f;
  --sx-color-background: #fff;
  --sx-color-on-background: #1c1b1f;
  --sx-color-outline: #79747e;
  --sx-color-outline-variant: #c4c7c5;
}
```

To apply custom styles inside a Quarto document, add a raw HTML block:

````html
```{=html}
<style>
  :root {
    --sx-color-primary: #0ea5e9;
  }
</style>
```
````

## Language

Schedule-X supports LTR and RTL layouts automatically via the `dir` attribute on the HTML element — no explicit configuration is needed for text direction. Set the display language with the `locale` option. See [Language documentation](https://schedule-x.dev/docs/calendar/language) for details.

### Supported Locales

| Language | Locale code |
|----------|-------------|
| Arabic (Egypt) | `ar-EG` |
| Bahasa Indonesia | `id-ID` |
| Catalan | `ca-ES` |
| Chinese (China) | `zh-CN` |
| Chinese (Taiwan) | `zh-TW` |
| Croatian | `hr-HR` |
| Czech | `cs-CZ` |
| Danish | `da-DK` |
| Dutch | `nl-NL` |
| English (UK) | `en-GB` |
| English (US) | `en-US` |
| Estonian | `et-EE` |
| Finnish | `fi-FI` |
| French | `fr-FR` |
| French (Switzerland) | `fr-CH` |
| German | `de-DE` |
| Hebrew | `he-IL` |
| Italian | `it-IT` |
| Japanese | `ja-JP` |
| Korean | `ko-KR` |
| Kyrgyz | `ky-KG` |
| Lithuanian | `lt-LT` |
| Macedonian | `mk-MK` |
| Norwegian (Bokmål) | `nb-NO` |
| Persian | `fa-IR` |
| Polish | `pl-PL` |
| Portuguese (BR) | `pt-BR` |
| Romanian | `ro-RO` |
| Russian | `ru-RU` |
| Serbian (Cyrillic) | `sr-RS` |
| Serbian (Latin) | `sr-Latn-RS` |
| Slovak | `sk-SK` |
| Slovenian | `sl-SI` |
| Spanish | `es-ES` |
| Swedish | `sv-SE` |
| Turkish | `tr-TR` |
| Ukrainian | `uk-UA` |

## Troubleshooting

### Calendar Not Displaying

- Check browser console for JavaScript errors
- Verify Quarto is rendering HTML format (`format: html`)
- Ensure the extension is installed: check `_extensions/schedulex/` exists
- Try a simple example with just YAML config

### Events Not Showing

- Check event date format: must be `"YYYY-MM-DD"` or `"YYYY-MM-DD HH:MM"`
- Verify events are within `min-date` and `max-date` if set
- Ensure event IDs are unique
- Check browser console for validation errors

### Events with `calendar-id` Not Showing

Schedule-X silently suppresses events whose `calendar-id` does not match a key defined in the `calendars` config. If your event data (YAML, inline JSON, or a delimited file) includes a `calendar-id` column or field, you must define a matching calendar entry for every distinct value used:

```yaml
schedulex:
  calendar-1:
    calendars:
      work:      # must match calendar-id: "work" in events
        color-name: "work"
        light-main: "#f91c45"
        light-container: "#ffd2dc"
        light-on-container: "#59000d"
    events:
      - id: 1
        title: "Standup"
        start: "2024-01-15 09:00"
        end: "2024-01-15 09:30"
        calendar-id: "work"
```

Events without a `calendar-id` are always rendered using the default color and are unaffected.

### File Events Not Loading

- Verify file path is relative to document location
- Check file uses correct delimiter (default is tab `\t`)
- Ensure first row contains headers matching event properties
- Verify file is UTF-8 encoded

### Events Look Dimmed

- Past events are dimmed by default when `dim-past-events: true`
- The extension compares each event's end time against the current time in the configured `timezone`
- Events that are still in progress are not dimmed
- Disable this behavior by setting `dim-past-events: false`

```yaml
schedulex:
  calendar-1:
    dim-past-events: false
```

Callback handlers (`callbacks.*`) and per-event `_options`/`_customContent` properties are **not implemented** in this version.

## Acknowledgements

- [Schedule-X](https://schedule-x.dev/) for the calendar library
- [Quarto](https://quarto.org/) for the publishing framework

---

2026 • Roy Francis
