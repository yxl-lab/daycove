#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$project_dir"

usage() {
    cat <<'USAGE'
Usage: scripts/build-app.sh [--version X.Y.Z] [--output-dir PATH] [--scratch-dir PATH] [--universal]

Build an ad-hoc signed Daycove.app for the current Mac architecture.
--universal builds Apple Silicon and Intel and combines them with lipo.
USAGE
}

version="$(plutil -extract CFBundleShortVersionString raw -o - Info.plist)"
output_arg="$project_dir/dist"
scratch_arg="$project_dir/.build/daycove-release"
universal=false

while (($#)); do
    case "$1" in
        --version|--output-dir|--scratch-dir)
            if (($# < 2)); then usage >&2; exit 2; fi
            case "$1" in
                --version) version="$2" ;;
                --output-dir) output_arg="$2" ;;
                --scratch-dir) scratch_arg="$2" ;;
            esac
            shift 2
            ;;
        --universal) universal=true; shift ;;
        --help|-h) usage; exit 0 ;;
        *) printf '未知参数：%s\n' "$1" >&2; usage >&2; exit 2 ;;
    esac
done

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf '版本必须是 X.Y.Z 格式：%s\n' "$version" >&2
    exit 2
fi

for tool in swift plutil codesign lipo; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf '缺少构建工具：%s\n' "$tool" >&2
        exit 1
    fi
done
plutil -lint Info.plist >/dev/null

mkdir -p "$output_arg" "$scratch_arg"
output_dir="$(cd "$output_arg" && pwd -P)"
scratch_dir="$(cd "$scratch_arg" && pwd -P)"

# SwiftPM's nested sandbox cannot start inside some managed workspaces. This
# package has no build plugins, and all caches stay in the chosen scratch dir.
export CLANG_MODULE_CACHE_PATH="$scratch_dir/module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$scratch_dir/module-cache"
mkdir -p "$CLANG_MODULE_CACHE_PATH"

native_architecture="$(uname -m)"
case "$native_architecture" in
    arm64|x86_64) ;;
    *) printf '不支持的 Mac 架构：%s\n' "$native_architecture" >&2; exit 1 ;;
esac
architectures=("$native_architecture")
if $universal; then architectures=(arm64 x86_64); fi
declare -a binaries=()
for architecture in "${architectures[@]}"; do
    build_path="$scratch_dir/swiftpm-$architecture"
    build_flags=(
        --disable-sandbox
        --scratch-path "$build_path"
        --cache-path "$scratch_dir/cache"
        --config-path "$scratch_dir/config"
        --security-path "$scratch_dir/security"
        --arch "$architecture"
        --configuration release
        -Xswiftc -gnone
        -Xswiftc -file-prefix-map -Xswiftc "$project_dir=/Daycove"
    )
    swift build "${build_flags[@]}" --product XiYuApp
    binary_dir="$(swift build "${build_flags[@]}" --show-bin-path)"
    binary_path="$binary_dir/XiYuApp"
    if [[ ! -x "$binary_path" ]]; then
        printf '未找到 %s 可执行文件：%s\n' "$architecture" "$binary_path" >&2
        exit 1
    fi
    binaries+=("$binary_path")
done

staging_dir="$(mktemp -d "$output_dir/.daycove-app-staging.XXXXXX")"
trap 'rm -rf "$staging_dir"' EXIT
app_path="$staging_dir/Daycove.app"
contents_path="$app_path/Contents"
mkdir -p "$contents_path/MacOS" "$contents_path/Resources/en.lproj" "$contents_path/Resources/zh-Hans.lproj"

if $universal; then
    lipo -create "${binaries[@]}" -output "$contents_path/MacOS/XiYuApp"
else
    cp "${binaries[0]}" "$contents_path/MacOS/XiYuApp"
fi
chmod +x "$contents_path/MacOS/XiYuApp"
actual_architectures="$(lipo -archs "$contents_path/MacOS/XiYuApp")"
for architecture in "${architectures[@]}"; do
    if [[ " $actual_architectures " != *" $architecture "* ]]; then
        printf '合并后的可执行文件缺少架构：%s\n' "$architecture" >&2
        exit 1
    fi
done

cp Info.plist "$contents_path/Info.plist"
plutil -replace CFBundleShortVersionString -string "$version" "$contents_path/Info.plist"
plutil -replace CFBundleVersion -string "$version" "$contents_path/Info.plist"
cp Resources/en.lproj/InfoPlist.strings "$contents_path/Resources/en.lproj/InfoPlist.strings"
cp Resources/zh-Hans.lproj/InfoPlist.strings "$contents_path/Resources/zh-Hans.lproj/InfoPlist.strings"

iconset_path="$staging_dir/AppIcon.iconset"
swift scripts/generate-icon.swift "$iconset_path" "$contents_path/Resources/AppIcon.icns"

touch "$contents_path/Resources/.daycove-generated"
codesign --force --sign - --timestamp=none "$app_path"
codesign --verify --strict --verbose=2 "$app_path"

destination="$output_dir/Daycove.app"
if [[ -e "$destination" ]]; then
    if [[ ! -f "$destination/Contents/Resources/.daycove-generated" ]]; then
        printf '目标位置已有非本脚本生成的应用，已停止：%s\n' "$destination" >&2
        exit 1
    fi
    rm -rf "$destination"
fi
mv "$app_path" "$destination"
printf '已生成：%s (%s, %s)\n' "$destination" "$version" "$actual_architectures"
