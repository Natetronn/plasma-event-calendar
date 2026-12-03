# Design boards

The popup designs behind the three layouts and the Clock tab, kept here as a backup of the
design canvas ("Plasma Event Calendar — popup redesign directions" on claude.ai).

- `boards/`: the canvas source. Each `*.dc.html` is one board, `canvas.json` places them, and
  `_runtime/` is what runs them. To view one, start a web server in `boards/`
  (`python3 -m http.server`) and open a board through it.
- `png/`: each board rendered at 2x.

| Board | Layout |
|---|---|
| `Main.dc.html` | A · Today First |
| `PlasmaNative.dc.html` | B · Plasma Native (the default) |
| `Compact.dc.html` | C · Compact, tabbed |
| `ClockTimers.dc.html`, `ClockAlarms.dc.html`, `ClockFocus.dc.html` | The Clock tab: Timers, Alarms, Focus |
| `Logo.dc.html` | The logo at 220 down to 16 px |

The PNGs in `../screenshots/` are these renders, used by the README. They are design mock-ups
with sample data, not captures of the running widget. The Today First and Plasma Native
boards show a wind tooltip, and the Compact board shows the wind line on its Up next card.

`logo/` holds the logo's SVG source and PNGs at 512, 256, 128, 64 and 32 px; the copies the widget
uses are `../logo/` and `package/contents/icons/logo.png`.
