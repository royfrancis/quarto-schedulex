# quarto-schedulex [![deploy](https://github.com/royfrancis/quarto-schedulex/actions/workflows/main.yml/badge.svg)](https://github.com/royfrancis/quarto-schedulex/actions/workflows/main.yml)

A Quarto extension to add Schedule-X calendars to HTML and RevealJS documents

![](preview.webp)

## Features

- Week, day, month and agenda views
- Events from YAML, inline JSON or CSV and TSV files
- Color categories for events
- Event details in a popup
- Follows light and dark mode
- Works in HTML documents and RevealJS presentations

## Install

- Requires Quarto >= 1.4.0
- In the root of the Quarto project, run in the terminal:

```bash
quarto add royfrancis/quarto-schedulex
```

This installs the extension in the `_extensions` folder.

## Usage

### YAML metadata

Define calendars in the YAML frontmatter and reference by label:

```markdown
---
schedulex:
  week:
    selected-date: "2024-01-15"
    day-boundaries-start: "08:00"
    day-boundaries-end: "14:00"
    week-grid-height: 480
    height: "640px"
    dim-past-events: false
    events:
      - id: 1
        title: "Team Standup"
        start: "2024-01-15 09:00"
        end: "2024-01-15 10:00"
      - id: 2
        title: "Project Review"
        start: "2024-01-17 10:00"
        end: "2024-01-17 12:00"
        location: "Room 2"
---

{{< schedulex week >}}
```

### Inline

All options can also be written in the shortcode. `events` is then a JSON list in single quotes. Options in the shortcode replace the same options in the YAML metadata.

```markdown
{{< schedulex views="week,day" selected-date="2024-01-16" events='[{"id":1,"title":"Planning","start":"2024-01-16 09:00","end":"2024-01-16 10:30"}]' >}}
```

### Events from a file

```markdown
{{< schedulex file="events.tsv" >}}
```

`events.tsv`, with a tab between the columns:

```
id	title	start	end	location
1	Meeting	2024-01-15 10:00	2024-01-15 11:00	Room A
2	Lunch	2024-01-15 12:00	2024-01-15 13:00	Cafeteria
```

Events from a file are added to the ones in `events`.

For more examples, see the [documentation](https://royfrancis.github.io/quarto-schedulex/).

## Options

### Views

| Option | Default | Description |
|---|---|---|
| `views` | `["week"]` | Views that readers can switch between: `week`, `day`, `month-grid` and `month-agenda`. In the shortcode, separate them with commas |
| `default-view` | First in `views` | View that is shown first |

`month-agenda` is the month view for small screens. When there are other views, it can't be chosen from the menu on wide screens. To show it everywhere, use it as the only view.

### Display

| Option | Default | Description |
|---|---|---|
| `height` | `800px` | Height of the calendar, as a CSS length |
| `width` | `100%` | Width of the calendar, as a CSS length |
| `is-dark` | Follows the page | `true` for dark mode, `false` for light mode |
| `toolbar` | `true` | Show the toolbar with the navigation, date picker and view menu |
| `tooltip` | `true` | Show event details in a popup when an event is clicked |
| `dim-past-events` | `true` | Dim events that have ended |
| `show-week-numbers` | `false` | Show ISO week numbers. When weeks don't start on Monday, the Thursday decides the number |
| `is-responsive` | `true` | Use a compact layout when the calendar is narrow |
| `skip-validation` | `false` | Skip the Schedule-X check of the events, which can be faster with many events |

### Language and time zone

| Option | Default | Description |
|---|---|---|
| `locale` | `en-US` | Language and format of dates and times. See [Languages](#languages) |
| `timezone` | Time zone of the reader | [Time zone](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones) that decides which events are in the past, such as `Europe/Stockholm`. Event times aren't converted, and the line that marks the current time uses the time zone of the reader |
| `first-day-of-week` | `1` | First day of the week, from `1` (Monday) to `7` (Sunday) |

### Dates

| Option | Default | Description |
|---|---|---|
| `selected-date` | Today | Date that is shown first, as `YYYY-MM-DD` |
| `min-date` | None | Earliest date that readers can go to |
| `max-date` | None | Latest date that readers can go to |

### Week and day views

| Option | Default | Description |
|---|---|---|
| `day-boundaries-start` | `00:00` | Time when the day starts. Only full hours |
| `day-boundaries-end` | `00:00` | Time when the day ends. Only full hours. If it's earlier than the start, the day continues after midnight |
| `week-grid-height` | `2500` | Height of the time grid in pixels |
| `week-grid-step` | `60` | Minutes between the lines: `15`, `30`, `60`, `120` or `180` |
| `week-n-days` | `7` | Number of days in the week view, from `1` to `7` |
| `week-event-width` | `95` | Width of events, in percent of the column |
| `week-event-overlap` | `true` | Let events at the same time overlap |
| `week-time-axis-format` | `{ hour: "numeric" }` | [Format](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Intl/DateTimeFormat/DateTimeFormat#options) of the hours, such as `{ hour: "2-digit", minute: "2-digit" }` |

### Month view

| Option | Default | Description |
|---|---|---|
| `month-n-events-per-day` | `8` | Number of events in a day before the rest are hidden behind a button |

### Events

| Option | Default | Description |
|---|---|---|
| `events` | None | List of events in YAML, or JSON in the shortcode |
| `file` | None | Path to a text file with events |
| `file-sep` | `,` for `.csv` files, otherwise a tab | Separator in the file, such as `;` or `\t` |
| `calendars` | None | Color categories. See [Categories](#categories) |

Each event has these properties. In a file, they are the column names.

| Property | Required | Description |
|---|---|---|
| `id` | Yes | A number or text that is unique in the calendar, with the characters `a-z`, `A-Z`, `0-9`, `_` and `-` |
| `start` | Yes | Start, as `YYYY-MM-DD` or `YYYY-MM-DD HH:MM` |
| `end` | Yes | End, in the same format as `start` |
| `title` | No | Title |
| `description` | No | Description, shown in the popup |
| `location` | No | Location |
| `people` | No | List of names |
| `calendar-id` | No | Name of a category in `calendars` |

About event files:

- The first row must have the column names. The order of the columns doesn't matter.
- Empty cells are skipped, and other columns are ignored.
- For several `people` in one cell, separate the names with commas and put quotes around the cell, such as `"Alice,Bob"`. This only works when all cells with people have quotes. Otherwise, each cell is one person.

### Categories

Categories give events their own colors. An event belongs to a category when its `calendar-id` is the name of the category. If there is no category with that name, the event has the default color.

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

| Property | Description |
|---|---|
| `color-name` | Name for the colors, in lowercase letters |
| `light-main`, `dark-main` | Color of the line at the side of the event |
| `light-container`, `dark-container` | Background color of the event |
| `light-on-container`, `dark-on-container` | Text color of the event |

If only the light or only the dark colors are set, they are used in both modes.

### Styling

Colors are CSS variables, which can be changed for all calendars in a document:

````markdown
```{=html}
<style>
:root {
  --sx-color-primary: #0ea5e9;
}
</style>
```
````

See the [Schedule-X theme](https://schedule-x.dev/docs/calendar/theme) for the variables. For other changes, use the class `quarto-schedulex`, or the id of a calendar, such as `#schedulex-week` for the label `week`.

### Languages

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

## Limitations

- Only HTML and RevealJS are supported. Other formats show nothing.
- Every event needs an `id`.
- Titles and other event texts are plain text. In YAML, Markdown and HTML formatting is removed.
- Paths of event files are relative to the document.
- An HTML page that has a dark theme only is seen as light. Set `is-dark: true` there.
- Callbacks, custom content and the list view of Schedule-X are not available.

## Acknowledgements

- [Schedule-X](https://schedule-x.dev/) for the calendar library
- [Preact](https://preactjs.com/) for the library that Schedule-X is built on
- [Quarto](https://quarto.org/) for the publishing framework

---

2027 • Roy Francis
