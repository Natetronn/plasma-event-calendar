#!/usr/bin/env bash
# Build a .plasmoid archive (for the KDE Store or "Install Widget From Local File...").
set -euo pipefail

cd "$(dirname "$0")"

for cmd in jq zip msgfmt; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: '$cmd' is not installed. Please install it and try again." >&2
        exit 1
    fi
done

version=$(jq -r '.KPlugin.Version // empty' package/metadata.json)
id=$(jq -r '.KPlugin.Id // empty' package/metadata.json)
if [ -z "$version" ] || [ -z "$id" ]; then
    echo "Error: failed to read KPlugin.Version/Id from package/metadata.json" >&2
    exit 1
fi

mkdir -p dist
out="$PWD/dist/plasma-event-calendar-v$version.plasmoid"
rm -f "$out"  # zip would otherwise add to an existing archive

# Work on a copy of package/, so compiled translations never end up in the source tree
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -r package/. "$stage/"

# Compile the translations (translate/*.po) into the .mo files Plasma loads
for po in package/translate/*.po; do
    lang=$(basename "$po" .po)
    mkdir -p "$stage/contents/locale/$lang/LC_MESSAGES"
    msgfmt -o "$stage/contents/locale/$lang/LC_MESSAGES/plasma_applet_$id.mo" "$po"
done

# Everything except the translation sources and compiled QML caches
(cd "$stage" && zip -qr "$out" . -x 'translate/*' '*.qmlc' '*.jsc' '*/__pycache__/*')

echo "Created $out"
