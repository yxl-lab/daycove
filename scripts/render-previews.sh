#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
target_dir=.build/preview-checks
export MACOSX_DEPLOYMENT_TARGET=13.0
mkdir -p "$target_dir/images"
swiftc -parse-as-library -module-name XiYuCore -emit-module -emit-library -static \
    Sources/XiYuCore/*.swift -emit-module-path "$target_dir/XiYuCore.swiftmodule" \
    -o "$target_dir/libXiYuCore.a"
swiftc -parse-as-library -I "$target_dir" -L "$target_dir" -lXiYuCore \
    Sources/XiYuApp/{Localization,Seascape,Controls,Companion,BreakViews,Reports,OptionsView,Session}.swift \
    Tests/PreviewChecks/main.swift -o "$target_dir/check"
"$target_dir/check" "$target_dir/images"
