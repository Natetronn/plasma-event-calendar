<p align="center"><img src="assets/logo.svg" width="128" alt="Plasma Event Calendar logo"></p>

# Plasma Event Calendar

A KDE Plasma 6 widget: a clock with a popup calendar, agenda and weather forecast that syncs with
Google Calendar and Google Tasks.

This is a Plasma 6 port of [Chris Holland's](https://github.com/Zren/plasma-applet-eventcalendar)
(@Zren) Event Calendar, which was written for Plasma 5 and is no longer maintained. See
[CHANGELOG.md](CHANGELOG.md) for what changed.

## Features

- **Calendar and agenda**: a month view next to a list of upcoming events, with weather for each day
- **Google Calendar and Google Tasks**: view, add and edit events; tick off tasks
- **Plasma's calendar plugins**, such as holidays and astronomical events
- **Weather**: daily forecast and an hourly meteogram from OpenWeatherMap or Environment Canada
- **Clock**: customizable panel clock with extra timezones in its tooltip
- **Timer**: a countdown timer with presets and an optional sound

## Screenshots

From the original Plasma 5 version; the Plasma 6 port looks much the same.

![](https://i.imgur.com/qdJ71sb.jpg)
![](https://i.imgur.com/Ow8UlFj.jpg)

## Requirements

- Plasma 6
- Python 3, for logging in to Google (a small local script catches Google's login redirect)

## Install

### From source

```sh
git clone https://github.com/Natetronn/plasma-event-calendar.git
cd plasma-event-calendar
./install.sh --restart
```

`install.sh` installs the widget for your user (or upgrades it if it is already installed) with
`kpackagetool6`, and `--restart` restarts Plasma so the new version loads. Then add
**Plasma Event Calendar** from **Add Widgets…**, or right-click your current clock → **Show
Alternatives…**.

To update later:

```sh
git pull
./install.sh --restart
```

The KDE Store's "Event Calendar" listing is the original Plasma 5 version, not this port.

### Uninstall

```sh
kpackagetool6 -t Plasma/Applet -r io.github.natetronn.eventcalendar
```

## Configure

1. Right-click the clock → **Configure Plasma Event Calendar…** → **Google Calendar**.
2. Google requires each user to have their own (free) login client. Follow the numbered steps
   shown there to create one, then click **Login with Google**, which opens your browser.
3. Choose which calendars and task lists to show, then click **Apply**.
4. On the **Weather** tab, pick your city. If OpenWeatherMap's search can't find it, try searching
   the web for [site:openweathermap.org/city](https://www.google.com/search?q=site%3Aopenweathermap.org%2Fcity+toronto)
   plus your city's name.

## Building a release

```sh
./pack.sh
```

This creates `event-calendar-v<version>.plasmoid` from `package/`, using the version in
`package/metadata.json`, with the translations compiled in. It needs `jq`, `zip` and `msgfmt`
(from gettext).

## Translations

Translations live in [`package/translate/`](package/translate/); see its README for how to add
one. After changing any text in the widget, refresh the template and merge it into every
language with `python3 tools/kpac i18n` (needs gettext), then commit the changed `.po` files.

## Reporting bugs

Please open an issue on [GitHub](https://github.com/Natetronn/plasma-event-calendar/issues).

## Credits

Originally created by [Chris Holland](https://github.com/Zren/plasma-applet-eventcalendar)
(@Zren) for Plasma 5, with contributions from many others (see the git history); the month view
is adapted from KDE's Plasma calendar. Ported to Plasma 6 and maintained by Nathan Doyle, building
on Chris Holland's own unfinished `plasma6` branch and `kpac` porting tool.

## License

GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL (the usual KDE licence: GPL version 2 or 3, or a later version accepted by KDE e.V.). See [`LICENSES/`](LICENSES/); [`LICENSE`](LICENSE) is the GPL-2.0 text. The widget's metadata names GPL-2.0, since Plasma's About page can only show a single licence.

The original widget by Chris Holland was released under the GPL without naming a version, and the files adapted from KDE's Plasma calendar (`MonthView.qml`, `DaysCalendar.qml`, `DayDelegate.qml`, `ClockView.qml`) are GPL version 2 or later; their original copyright headers are kept as-is.

The bundled [Weather Icons](https://erikflowers.github.io/weather-icons/) font (`package/contents/fonts/weathericons-regular-webfont.ttf`) by Erik Flowers and Lukas Bischoff is licensed separately under the SIL Open Font License 1.1; see [`LICENSES/OFL-1.1.txt`](LICENSES/OFL-1.1.txt).
