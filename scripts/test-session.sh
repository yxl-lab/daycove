#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
temporary_dir="$(mktemp -d /private/tmp/xiyu-session.XXXXXX)"
trap 'rm -rf "$temporary_dir"' EXIT
architecture="$(uname -m)"
case "$architecture" in
    arm64|x86_64) ;;
    *) print -u2 "Unsupported Mac architecture: $architecture"; exit 1 ;;
esac

export CLANG_MODULE_CACHE_PATH="$temporary_dir/clang-cache"
export SWIFT_MODULECACHE_PATH="$temporary_dir/swift-cache"
target="${architecture}-apple-macosx13.0"

# Build the real core module, then compile the real Session and Localization
# sources into a command-line test process. Nothing is written to the app.
swiftc -parse-as-library -swift-version 6 -strict-concurrency=complete \
    -target "$target" -emit-library -emit-module -module-name XiYuCore \
    -emit-module-path "$temporary_dir/XiYuCore.swiftmodule" \
    "$project_dir"/Sources/XiYuCore/*.swift \
    -o "$temporary_dir/libXiYuCore.dylib"

swiftc -parse-as-library -swift-version 6 -strict-concurrency=complete \
    -target "$target" -I "$temporary_dir" -L "$temporary_dir" -lXiYuCore \
    -Xlinker -rpath -Xlinker "$temporary_dir" \
    "$project_dir/Sources/XiYuApp/Seascape.swift" \
    "$project_dir/Sources/XiYuApp/Localization.swift" \
    "$project_dir/Sources/XiYuApp/Session.swift" \
    "$project_dir/Tests/SessionChecks/main.swift" \
    -o "$temporary_dir/session-checks"

"$temporary_dir/session-checks"
