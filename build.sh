#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
compile() {
    xcrun swiftc -swift-version 5 -target arm64-apple-macosx14.0 "$@"
}
case "${1:-test}" in
test)
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    compile -D CHECKS Sources/{Playback,PhraseReader,Wave}.swift Tests/*.swift -o "$tmp/test"
    "$tmp/test"
    compile -D FIXTURE Sources/*.swift Tests/Fake.swift -o "$tmp/controls"
    "$tmp/controls"
    compile -typecheck Sources/*.swift
    ;;
build)
    mkdir -p build
    app=build/HeartGuide.app
    [[ ! -e "$app" && ! -L "$app" ]] || { echo "Move the previous build out of build/ first." >&2; exit 1; }
    stage=$(mktemp -d build/staging.XXXXXX)
    trap 'rm -rf "$stage"' EXIT
    final="$app"
    app="$stage/HeartGuide.app"
    mkdir -p "$app/Contents/MacOS"
    compile -O Sources/*.swift -o "$app/Contents/MacOS/HeartGuide"
    cp Info.plist "$app/Contents/"
    "${PYTHON:-python3.11}" -ISB package.py "$app/Contents/Resources/Heart"
    codesign --force --sign - --entitlements Sandbox.plist "$app"
    codesign --verify --strict "$app"
    mv "$app" "$final"
    ;;
*) exit 2 ;;
esac
