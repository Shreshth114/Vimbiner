#!/bin/sh
# Build locally. Never install, launch or change permissions.
set -eu
cd "$(dirname "$0")"
output="$PWD/build"
app="$output/Vimbiner.app"
if [ -e "$app" ] || [ -L "$app" ]; then
    echo "Move build/Vimbiner.app out of the way before rebuilding." >&2
    exit 1
fi
/usr/bin/plutil -lint Info.plist
/bin/mkdir -p "$output"
stage=$(/usr/bin/mktemp -d "$output/.stage.XXXXXXXX")
trap '/bin/rm -rf "$stage"' EXIT
bundle="$stage/Vimbiner.app"
/bin/mkdir -p "$bundle/Contents/MacOS"
/bin/cp Info.plist "$bundle/Contents/Info.plist"
/usr/bin/xcrun swiftc -swift-version 6 -parse-as-library -Osize -whole-module-optimization \
    -target "$(/usr/bin/uname -m)-apple-macos14.0" Vimbiner.swift \
    -o "$bundle/Contents/MacOS/Vimbiner"
/usr/bin/codesign --force --sign - --timestamp=none --options runtime "$bundle"
/usr/bin/codesign --verify --strict "$bundle"
/bin/mv -n "$bundle" "$app"
echo 'Built build/Vimbiner.app'
