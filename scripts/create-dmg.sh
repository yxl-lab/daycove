#!/usr/bin/env bash
# Package an already signed Daycove bundle without modifying its contents.
set -euo pipefail
[[ $# == 2 ]] || { echo "Usage: create-dmg.sh Daycove.app output.dmg" >&2; exit 2; }
app=$1
image=$2
[[ -d "$app" && ! -e "$image" && ! -L "$image" ]] || exit 1
version="$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")"
folder="$(mktemp -d "$(dirname "$image")/.daycove-contents.XXXXXX")"
trap 'rm -rf "$folder"' EXIT
ditto "$app" "$folder/Daycove.app"
ln -s /Applications "$folder/Applications"
hdiutil create -volname "Daycove $version" -srcfolder "$folder" -format UDZO "$image"
hdiutil verify -quiet "$image"
