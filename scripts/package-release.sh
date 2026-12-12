#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$project_dir"

usage() {
    cat <<'USAGE'
Usage: scripts/package-release.sh [--version X.Y.Z] [--output-dir PATH] [--scratch-dir PATH] [--universal]

Build Daycove.app, a drag-to-Applications DMG, and its SHA-256 checksum.
Existing DMG/checksum files are never overwritten; choose a new version for
the next release or remove an old local package explicitly.
USAGE
}

version="$(plutil -extract CFBundleShortVersionString raw -o - Info.plist)"
output_arg="$project_dir/dist"
arguments=("$@")
while (($#)); do
    case "$1" in
        --version|--output-dir|--scratch-dir)
            if (($# < 2)); then usage >&2; exit 2; fi
            case "$1" in
                --version) version="$2" ;;
                --output-dir) output_arg="$2" ;;
            esac
            shift 2
            ;;
        --universal) shift ;;
        --help|-h) usage; exit 0 ;;
        *) printf '未知参数：%s\n' "$1" >&2; usage >&2; exit 2 ;;
    esac
done

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf '版本必须是 X.Y.Z 格式：%s\n' "$version" >&2
    exit 2
fi
for tool in hdiutil shasum ditto codesign; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf '缺少打包工具：%s\n' "$tool" >&2
        exit 1
    fi
done

mkdir -p "$output_arg"
output_dir="$(cd "$output_arg" && pwd -P)"
dmg_name="Daycove-$version.dmg"
dmg_path="$output_dir/$dmg_name"
checksum_path="$dmg_path.sha256"
if [[ -e "$dmg_path" || -e "$checksum_path" ]]; then
    printf '发行文件已存在，已停止：%s\n' "$dmg_path" >&2
    exit 1
fi

"$project_dir/scripts/build-app.sh" "${arguments[@]}"
app_path="$output_dir/Daycove.app"
codesign --verify --strict --verbose=2 "$app_path"

staging_dir="$(mktemp -d "$output_dir/.daycove-dmg-staging.XXXXXX")"
trap 'rm -rf "$staging_dir"' EXIT
mkdir -p "$staging_dir/content"
ditto "$app_path" "$staging_dir/content/Daycove.app"
ln -s /Applications "$staging_dir/content/Applications"

hdiutil create -quiet -volname "Daycove $version" -srcfolder "$staging_dir/content" \
    -format UDZO "$staging_dir/$dmg_name"
hdiutil verify -quiet "$staging_dir/$dmg_name"
mv "$staging_dir/$dmg_name" "$dmg_path"
(
    cd "$output_dir"
    shasum -a 256 "$dmg_name" > "$dmg_name.sha256"
    shasum -a 256 -c "$dmg_name.sha256"
)
printf '已生成：%s\n校验值：%s\n' "$dmg_path" "$checksum_path"
