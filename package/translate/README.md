# Translate

## Status

|  Locale  |  Lines  | % Done|
|----------|---------|-------|
| Template |     245 |       |
| da       |  72/245 |   29% |
| de       |  91/245 |   37% |
| el       |  63/245 |   25% |
| es       |  94/245 |   38% |
| fi       |  91/245 |   37% |
| fr       |  74/245 |   30% |
| he       |  95/245 |   38% |
| it       |  91/245 |   37% |
| ja       |  68/245 |   27% |
| ko       |  92/245 |   37% |
| nl       |  95/245 |   38% |
| pl       |  58/245 |   23% |
| pt_BR    |  91/245 |   37% |
| pt_PT    |  90/245 |   36% |
| ru       |  91/245 |   37% |
| sl       |  76/245 |   31% |
| sv       |  73/245 |   29% |
| tr       |  72/245 |   29% |
| uk       |  62/245 |   25% |
| zh_CN    |  65/245 |   26% |


## New Translations

* Fill out [`template.pot`](template.pot) with your translations then open a [new issue](https://github.com/Natetronn/plasma-event-calendar/issues/new), name the file `spanish.txt`, attach the txt file to the issue (drag and drop).

Or if you know how to make a pull request

* Copy the `template.pot` file and name it your locale's code (Eg: `en`/`de`/`fr`) with the extension `.po`. Then fill out all the `msgstr ""`.
* Your region's locale code can be found at: https://stackoverflow.com/questions/3191664/list-of-all-locales-and-their-short-codes/28357857#28357857

## Scripts

Chris Holland's (@Zren) [`kpac`](https://github.com/Zren/plasma-applet-lib/blob/master/kpac) script runs the `gettext` commands for you, parsing the `metadata.json` and filling out any placeholders. It lives at `tools/kpac`; run it from the repository root.


* `python3 tools/kpac i18n` will parse the `i18n()` calls in the `*.qml` files and write it to the `template.pot` file. Then it will merge any changes into the `*.po` language files. Then it converts the `*.po` files to it's binary `*.mo` version and move it to `contents/locale/...` which will bundle the translations in the `*.plasmoid` without needing the user to manually install them.
* `python3 tools/kpac localetest` will convert the `.po` to the `*.mo` files then run `plasmoidviewer` (part of `plasma-sdk`).

## How it works

Since KDE Frameworks v5.37, translations can be bundled with the zipped `*.plasmoid` file downloaded from the store.

* `xgettext` extracts the messages from the source code into a `template.pot`.
* Translators copy the `template.pot` to `fr.po` to translate the French language.
* When the source code is updated, we use `msgmerge` to update the `fr.po` based on the updated `template.pot`.
* When testing or releasing the widget, we convert the `.po` files to their binary `.mo` form with `msgfmt`.

The binary `.mo` translation files are placed in `package/contents/locale/` so you may want to add `*.mo` to your `.gitignore`.

```
package/contents/locale/fr/LC_MESSAGES/plasma_applet_io.github.natetronn.eventcalendar.mo
```

## Links

* https://develop.kde.org/docs/plasma/widget/translations-i18n/
* https://l10n.kde.org/stats/gui/trunk-kf5/team/fr/plasma-desktop/
* https://techbase.kde.org/Development/Tutorials/Localization/i18n_Build_Systems
* https://api.kde.org/frameworks/ki18n/html/prg_guide.html

> Version 8 of [Zren's i18n scripts](https://github.com/Zren/plasma-applet-lib).
