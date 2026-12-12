#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
temporary_dir="$(mktemp -d /private/tmp/xiyu-presence.XXXXXX)"
trap 'rm -rf "$temporary_dir"' EXIT
architecture="$(uname -m)"
case "$architecture" in
    arm64|x86_64) ;;
    *) print -u2 "Unsupported Mac architecture: $architecture"; exit 1 ;;
esac

env CLANG_MODULE_CACHE_PATH="$temporary_dir/clang-cache" \
    SWIFT_MODULECACHE_PATH="$temporary_dir/swift-cache" \
    swiftc -parse-as-library -swift-version 6 -strict-concurrency=complete \
    -target "${architecture}-apple-macosx13.0" \
    "$project_dir/Sources/XiYuApp/PresenceMonitor.swift" \
    "$project_dir/Tests/PresenceChecks/main.swift" \
    -o "$temporary_dir/presence-checks"

"$temporary_dir/presence-checks"
