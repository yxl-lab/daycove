#!/usr/bin/env bash
# Also suitable for a fresh copy downloaded from a release page.
set -euo pipefail
[[ $# == 1 && -f "$1" && "$1" == *.dmg ]] || {
    echo "Usage: verify-notarized.sh /path/to/Daycove-X.Y.Z.dmg" >&2
    exit 2
}
image="$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")"
developer_id='anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists'
bundle_id='io.github.yxl-lab.daycove'
hdiutil verify -quiet "$image"
codesign --verify --strict --verbose=2 -R="$developer_id and identifier \"$bundle_id.dmg\"" "$image"
xcrun stapler validate "$image"
spctl --assess --type open --context context:primary-signature --verbose=4 "$image"

# Check the bytes and signatures users receive from the mounted image.
work="$(mktemp -d "${TMPDIR:-/tmp}/daycove-check.XXXXXX")"
mounted=false
cleanup() {
    if $mounted; then hdiutil detach "$work/volume" || return 1; fi
    rm -rf "$work"
}
trap cleanup EXIT
hdiutil attach -readonly -nobrowse -mountpoint "$work/volume" "$image"
mounted=true
app="$work/volume/Daycove.app"
[[ -d "$app" && ! -L "$app" && "$(readlink "$work/volume/Applications")" == /Applications ]]
version="$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")"
[[ "$(basename "$image")" == "Daycove-$version.dmg" ]]
lipo "$app/Contents/MacOS/XiYuApp" -verify_arch arm64 x86_64
codesign --verify --strict --all-architectures --deep --verbose=2 \
    -R="$developer_id and identifier \"$bundle_id\"" "$app"
image_details="$(codesign -dv --verbose=4 "$image" 2>&1)"
grep -q '^Timestamp=' <<<"$image_details"
team="$(sed -n 's/^TeamIdentifier=//p' <<<"$image_details")"
[[ "$team" =~ ^[A-Z0-9]{10}$ ]]
if [[ -n "${DAYCOVE_EXPECTED_TEAM_ID:-}" && "$team" != "$DAYCOVE_EXPECTED_TEAM_ID" ]]; then
    echo 'Unexpected signing team.' >&2
    exit 1
fi
for arch in arm64 x86_64; do
    details="$(codesign -dv --verbose=4 --arch "$arch" "$app" 2>&1)"
    grep -q '^Timestamp=' <<<"$details"
    grep -q 'flags=.*runtime' <<<"$details"
    grep -qx "TeamIdentifier=$team" <<<"$details"
done
spctl --assess --type execute --verbose=4 "$app"

# Test the app from the actual image, including when resuming a submission
# on another Mac. Only the temporary copy is modified.
copy="$work/Daycove.app"
ditto "$app" "$copy"
hdiutil detach "$work/volume"
mounted=false
xcrun stapler staple "$copy"
xcrun stapler validate "$copy"
codesign --verify --strict --all-architectures --verbose=2 "$copy"
if command -v syspolicy_check >/dev/null; then
    syspolicy_check distribution "$copy"
else
    spctl --assess --type execute --verbose=4 "$copy"
fi
echo "Verified Daycove $version for Apple silicon and Intel, team $team."
