#!/usr/bin/env bash
# Only local Keychain identities and notarytool profiles are used here.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$(pwd -P)"
profile="${DAYCOVE_NOTARY_PROFILE:-daycove-notary}"
identity="${DAYCOVE_SIGNING_IDENTITY:-}"
usage() {
    cat <<'HELP'
Usage: scripts/notarize-release.sh --check
       scripts/notarize-release.sh X.Y.Z
       scripts/notarize-release.sh --resume X.Y.Z

Checks the local Developer ID Application identity and notarytool profile.
A new release builds for both architectures and submits the signed DMG to Apple.
Only verified results appear in dist/notarized/X.Y.Z/. Nothing is published.
DAYCOVE_SIGNING_IDENTITY    Optional certificate SHA-1 from security find-identity
DAYCOVE_NOTARY_PROFILE     Keychain profile name (default daycove-notary)
HELP
}
fail() { echo "$*" >&2; exit 1; }
mode=build
case "${1:-}" in
    --check) mode=check; shift ;;
    --resume) mode=resume; shift ;;
    -h|--help) usage; exit 0 ;;
esac

if [[ $mode == check ]]; then
    [[ $# == 0 ]] || { usage >&2; exit 2; }
else
    [[ $# == 1 && "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { usage >&2; exit 2; }
    version="$1"
    work="$root/.build/notary/$version"
    output="$root/dist/notarized/$version"
    name="Daycove-$version.dmg"
    image="$work/$name"
    app="$work/Daycove.app"
    [[ ! -e "$output" && ! -L "$output" ]] || fail "已存在正式产物，请核对版本号。"
    if [[ $mode == resume ]]; then
        [[ -s "$work/submission.json" && -f "$image" ]] || fail "没有可继续的公证提交。"
    elif [[ -e "$work" || -L "$work" ]]; then
        fail "工作目录已存在。若已取得提交 ID，请用 --resume $version。否则先检查 notarytool history 和 $work，确认没有提交后移走旧目录再重试。"
    fi
fi

xcrun --find notarytool >/dev/null
xcrun --find stapler >/dev/null
if [[ $mode != resume ]]; then
    # Pick a full fingerprint, never a partial name or an ad hoc identity.
    ids="$(security find-identity -v -p codesigning | awk '/"Developer ID Application: / {print $2}')"
    [[ -n "$ids" ]] || fail "本机没有有效的 Developer ID Application 证书及对应私钥。"
    if [[ -z "$identity" ]]; then
        [[ "$ids" != *$'\n'* ]] || fail "发现多个签名身份，请指定 DAYCOVE_SIGNING_IDENTITY。"
        identity="$ids"
    fi
    [[ "$identity" =~ ^[0-9A-Fa-f]{40}$ ]] && grep -Fxiq "$identity" <<<"$ids" ||
        fail "所选证书不是有效的 Developer ID Application 身份。"
fi
xcrun notarytool history --keychain-profile "$profile" --output-format json >/dev/null ||
    fail "无法验证公证凭据，请检查网络或在本机配置 notarytool 钥匙串。"
if [[ $mode == check ]]; then
    echo '签名身份和 Apple 公证凭据可用，未提交任何文件。'
    exit 0
fi

if [[ $mode == build ]]; then
    mkdir -p "$root/.build/notary"
    mkdir -m 700 "$work"
    scripts/build-app.sh --universal --version "$version" --output-dir "$work"
    # The development build is only an input. Replace its ad hoc signature
    # after lipo and all resource copying, before placing it in the image.
    codesign --force --sign "$identity" --options runtime --timestamp "$app"
    codesign --verify --strict --all-architectures --verbose=2 "$app"
    scripts/create-dmg.sh "$app" "$image"
    codesign --sign "$identity" --timestamp --identifier io.github.yxl-lab.daycove.dmg "$image"
    codesign --verify --strict --verbose=2 "$image"
    hdiutil verify -quiet "$image"
    (cd "$work" && shasum -a 256 "$name" > submitted.sha256)
    # Save the submission ID separately so a network interruption doesn't
    # require rebuilding or sending a second submission.
    xcrun notarytool submit "$image" --no-wait --keychain-profile "$profile" \
        --output-format json > "$work/submission.json"
fi

(cd "$work" && shasum -a 256 -c submitted.sha256)
id="$(plutil -extract id raw -o - "$work/submission.json")"
[[ "$id" =~ ^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$ ]] ||
    fail 'Apple 没有返回有效的提交 ID。'
echo "Apple 公证提交 $id，若中断可运行 scripts/notarize-release.sh --resume $version"
xcrun notarytool wait "$id" --keychain-profile "$profile" --output-format json > "$work/result.json" ||
    xcrun notarytool info "$id" --keychain-profile "$profile" --output-format json > "$work/result.json"
status="$(plutil -extract status raw -o - "$work/result.json")"
xcrun notarytool log "$id" --keychain-profile "$profile" > "$work/log.json" ||
    fail "无法下载公证日志，Apple 状态为 $status。稍后请用 --resume $version。"
[[ "$status" == Accepted ]] || fail "Apple 状态为 $status。请检查 $work/log.json。"
[[ "$(plutil -extract status raw -o - "$work/log.json")" == Accepted ]] ||
    fail '公证日志与提交状态不符，已停止。'
job="$(plutil -extract jobId raw -o - "$work/log.json")"
[[ "$(printf '%s' "$job" | tr A-F a-f)" == "$(printf '%s' "$id" | tr A-F a-f)" ]] ||
    fail '公证日志中的提交 ID 不匹配。'
(cd "$work" && shasum -a 256 -c submitted.sha256)

# Preserve the submitted bytes for retries. Make a copy for stapling and
# calculate its public checksum only after the ticket is attached.
mkdir -p "$root/dist/notarized"
stage="$(mktemp -d "$root/dist/notarized/.staging.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
cp "$image" "$stage/$name"
xcrun stapler staple "$stage/$name"
scripts/verify-notarized.sh "$stage/$name"
(
    cd "$stage"
    shasum -a 256 "$name" > "$name.sha256"
    shasum -a 256 -c "$name.sha256"
)
[[ ! -e "$output" && ! -L "$output" ]] || fail '目标版本已存在。'
mv "$stage" "$output"
echo "已通过公证和本机验证，尚未发布。请检查 $work/log.json 和 $output/$name。"
