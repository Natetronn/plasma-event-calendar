<p align="center"><img src="assets/logo/logo.svg" width="128" alt="Plasma Event Calendar logo"></p>

# Plasma Event Calendar

A KDE Plasma 6 widget: a clock with a popup calendar, agenda and weather forecast that syncs with
Google Calendar and Google Tasks, plus timers, alarms and a Pomodoro focus timer.

This is a Plasma 6 port of [Chris Holland's](https://github.com/Zren/plasma-applet-eventcalendar)
(@Zren) Event Calendar, which was written for Plasma 5 and is no longer maintained. See
[CHANGELOG.md](CHANGELOG.md) for what changed.

## Features

- **Three layouts**, picked in Configure → Layout:
  - **Plasma Native** (the default): the month and a 5-day forecast beside your agenda, with a
    footer for the clock (timers, alarms, focus), new events, refresh and settings
  - **Today First**: today's date and weather up top, the next hours' forecast on a temperature
    curve with the daily highs and lows underneath, then the month and agenda
  - **Compact**: one narrow column with Agenda, Month and Clock tabs, opening on an "Up next"
    card with your next event and today's weather
- **Agenda**: your upcoming days at a glance, with start times, lengths, calendar colours and
  Google Meet links; add an event to any day from its heading
- **Google Calendar and Google Tasks**: view, add and edit events; tick off tasks
- **Plasma's calendar plugins**, such as holidays and astronomical events
- **Weather** from OpenWeatherMap (with your own free API key) or Environment Canada; hover the forecast for the wind
  (speed, direction and gusts), in km/h or mph to match your units
- **Clock**: customizable panel clock with extra time zones in its tooltip
- **Timer and alarms**: a countdown timer with presets and an optional sound, extra labelled
  timers you can pause, reset or extend, and alarms with a time, a label and repeat days. Alarms
  and timers ring while the popup is closed; an alarm that came due while Plasma was off rings
  as "missed" when it's back. Tap an alarm to change it. (Extra timers, alarms and Focus are
  behind the Clock button on every layout.)
- **Focus (Pomodoro)**: focus sessions and short and long breaks behind the Clock button, with a
  notification at each phase end, optional auto-start and a count of today's sessions; lengths
  are set on the Layout page.
- **Reminders**: notifications before events and when they start. They are Plasma's own
  notifications, so Do Not Disturb silences their sounds; in System Settings → Notifications they
  are listed under "System Notifications", since a widget can't add an entry of its own.

## Screenshots

Plasma Native layout (the default):

![Plasma Native layout: the month and a 5-day forecast beside the agenda](assets/screenshots/plasma-native.png)

Today First layout:

![Today First layout: today's weather and the next hours above the month and agenda](assets/screenshots/today.png)

Compact layout:

![Compact layout: Agenda tab with the Up next card](assets/screenshots/compact.png)

The Clock tab: timers, alarms and a focus timer.

<img src="assets/screenshots/clock-timers.png" alt="Clock tab: Timers" width="31%"> <img src="assets/screenshots/clock-alarms.png" alt="Clock tab: Alarms" width="31%"> <img src="assets/screenshots/clock-focus.png" alt="Clock tab: Focus" width="31%">

These pictures use sample data; their sources are in [assets/designs](assets/designs).

## Requirements

- Plasma 6
- Python 3, only for the Google login (a small local script, using just Python's standard
  library). Notifications and their sounds go through Plasma itself, so nothing else is needed.
- `secret-tool`, to keep the Google login in the system keyring (KWallet on Plasma). Most
  distributions include it with libsecret; on Debian and Ubuntu, install `libsecret-tools`.

## Install

### From source

```sh
git clone https://github.com/natetronn/plasma-event-calendar.git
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

### From a release

It is also on the [KDE Store](https://store.kde.org/p/2383430/). (The Store's older "Event Calendar"
listing is the original Plasma 5 version, not this port.) Or download the `.plasmoid` from the
[latest release](https://github.com/natetronn/plasma-event-calendar/releases/latest) and install it
(use `-u` instead of `-i` to upgrade):

```sh
kpackagetool6 -t Plasma/Applet -i plasma-event-calendar-v1.2.2.plasmoid
```

Then add the widget as described above.

### Uninstall

```sh
kpackagetool6 -t Plasma/Applet -r io.github.natetronn.eventcalendar
```

## Configure

1. Right-click the clock → **Configure Plasma Event Calendar…** → **Google Calendar**.
2. Google requires each user to have their own (free) login client. Follow the setup steps
   shown there to create one in Google Cloud's Personal mode (a few minutes, no review, and the
   login doesn't expire), then click **Login with Google**, which opens your browser. On
   Google's permissions page, tick every box.
3. Choose which calendars and task lists to show.
4. On the **Weather** page, get a free OpenWeatherMap API key (the steps are shown there; a new
   key can take an hour or two to start working), paste it in, and find your city. If the
   search can't find it, try searching the web for
   [site:openweathermap.org/city](https://www.google.com/search?q=site%3Aopenweathermap.org%2Fcity+toronto)
   plus your city's name. Canadian cities can use Environment Canada instead, with no key.
5. On the **Layout** page, choose a popup layout (Plasma Native, Today First or Compact).

## Google login and privacy

- The login is kept in your system keyring (KWallet on Plasma, through the Secret Service API),
  never in the widget's settings file. The widget itself only holds a short-lived access token,
  in memory.
- It asks Google only for what the widget uses: your events (to show, add, edit and delete them),
  the list of your calendars (read only), and Google Tasks. It can't delete calendars or change
  who they're shared with.
- The login goes straight from your computer to Google, with your own Google Cloud client; there
  is no server in between. **Logout** in the settings revokes it at Google too. You can also
  remove it any time at [myaccount.google.com/permissions](https://myaccount.google.com/permissions).

## Building a release

```sh
./pack.sh
```

This creates `dist/plasma-event-calendar-v<version>.plasmoid` from `package/`, using the version in
`package/metadata.json`, with the translations compiled in. It needs `jq`, `zip` and `msgfmt`
(from gettext).

The Google login script has tests (no network or keyring needed):

```sh
python3 -m unittest discover -s tests
```

## Translations

Translations live in [`package/translate/`](package/translate/); see its README for how to add
one. After changing any text in the widget, refresh the template and merge it into every
language with `python3 tools/kpac i18n` (needs gettext), then commit the changed `.po` files. The translations were written by AI without a native-speaker
review; if a word reads wrong ("Focus", "Alarm" and the Google Cloud setup steps are the likeliest),
please open an issue.

## Reporting bugs

Please open an issue on [GitHub](https://github.com/natetronn/plasma-event-calendar/issues).

## AI assistance

This port was developed with AI assistance (Claude Code) and tested by running it in Plasma. It is
provided as-is, with no warranty (see the licence below): use it at your own risk. The translations
were written by AI without a native-speaker review; corrections are welcome as issues.

## Support

The widget is free. If you find it useful and want to say thanks, you can [buy me a coffee on Ko-fi](https://ko-fi.com/natetronn). It's entirely optional.

## Credits

Originally created by [Chris Holland](https://github.com/Zren/plasma-applet-eventcalendar)
(@Zren) for Plasma 5, with contributions from many others (see the git history). Ported to Plasma 6 and maintained by Nathan Doyle, building
on Chris Holland's own unfinished `plasma6` branch and `kpac` porting tool.

## License

GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL (the usual KDE licence: GPL version 2 or 3, or a later version accepted by KDE e.V.). See [`LICENSES/`](LICENSES/); [`LICENSE`](LICENSE) is the GPL-2.0 text. The widget's metadata names GPL-2.0, since Plasma's About page can only show a single licence.

The original widget by Chris Holland was released under the GPL without naming a version, and the files adapted from KDE's Plasma calendar (`ClockView.qml`) are GPL version 2 or later; their original copyright headers are kept as-is.

The bundled [Weather Icons](https://erikflowers.github.io/weather-icons/) font (`package/contents/fonts/weathericons-regular-webfont.ttf`) by Erik Flowers and Lukas Bischoff is licensed separately under the SIL Open Font License 1.1; see [`LICENSES/OFL-1.1.txt`](LICENSES/OFL-1.1.txt).
