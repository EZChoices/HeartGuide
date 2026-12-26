#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
    dev|suite) ;;
    *) echo "Internal fixture helper. Use the Python benchmark." >&2; exit 2 ;;
esac
shasum -a 256 -c Bench/fixtures.sha256 >&2
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Check.app"
mkdir -p "$app/Contents/MacOS"
sed -n '/^<?xml/,/^<\/plist>/p' sandbox-test.sh | sed 's/HeartGuideSyntheticCheck/HeartGuideLexical/g;s/SilentCheck/Check/g' > "$app/Contents/Info.plist"
lex=Sources/Lexicon.swift
xcrun swiftc -O "$lex" Bench/Lexical.swift -o "$app/Contents/MacOS/Check"
codesign --force --sign - --entitlements Sandbox.plist "$app"
codesign --verify --strict "$app"
if [[ "$1" == dev ]]; then
    "$app/Contents/MacOS/Check" < Bench/dev.txt
else
    cut -d '|' -f 4 Bench/held.tsv Bench/new.tsv | "$app/Contents/MacOS/Check"
fi
