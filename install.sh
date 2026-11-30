#!/usr/bin/env bash
# Install the widget for the current user, or upgrade it if already installed.
# Pass --restart to restart Plasma afterwards, so the new version loads.
set -euo pipefail

cd "$(dirname "$0")"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "Error: kpackagetool6 not found (it comes with Plasma 6 / KPackage)." >&2
    exit 1
fi

id=$(sed -n 's/.*"Id": *"\([^"]*\)".*/\1/p' package/metadata.json)
if [ -z "$id" ]; then
    echo "Error: couldn't read KPlugin.Id from package/metadata.json" >&2
    exit 1
fi

if kpackagetool6 -t Plasma/Applet --list 2>/dev/null | grep -qx "$id"; then
    kpackagetool6 -t Plasma/Applet --upgrade package
    echo "Upgraded $id."
else
    kpackagetool6 -t Plasma/Applet --install package
    echo "Installed $id. Add it from Add Widgets."
fi

if [ "${1:-}" = "--restart" ]; then
    # Plasma loads a widget's code only when it starts. Quit it with kquitapp6, which also
    # works when plasmashell was started outside systemd (systemctl stop would miss that),
    # then start it again as the usual systemd service.
    if pgrep -x plasmashell >/dev/null; then
        kquitapp6 plasmashell >/dev/null 2>&1 || true
        for _ in $(seq 1 30); do pgrep -x plasmashell >/dev/null || break; sleep 0.5; done
    fi
    if systemctl --user cat plasma-plasmashell.service >/dev/null 2>&1; then
        systemctl --user start plasma-plasmashell.service
    else
        kstart plasmashell >/dev/null 2>&1 &
    fi
    echo "Restarted Plasma."
else
    echo "Restart Plasma to load the new version: ./install.sh --restart"
fi
