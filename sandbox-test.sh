#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/SilentCheck.app"
mkdir -p "$app/Contents/MacOS"
src=build/HeartGuide.app
codesign --verify --strict "$src"
if find "$src" -iname '*espeak*' -o -iname '*phonemizer*' | grep -q .; then exit 1; fi
cp -R "$src/Contents/Resources" "$app/Contents/"
cat > "$app/Contents/Info.plist" <<'END'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.heartguide.community.HeartGuideSyntheticCheck</string>
<key>CFBundleExecutable</key><string>SilentCheck</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
END
xcrun swiftc -swift-version 5 -O Sources/{Playback,PhraseReader,Heart,Lexicon}.swift Bench/Integration.swift -o "$app/Contents/MacOS/SilentCheck"
codesign --force --sign - --entitlements Sandbox.plist "$app"
codesign --verify --strict "$app"
codesign -d --entitlements - "$app"
"$app/Contents/MacOS/SilentCheck" "$@"
