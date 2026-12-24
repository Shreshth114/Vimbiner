#!/bin/sh
# The test binary excludes the menu app and the system keyboard filter.
set -eu
cd "$(dirname "$0")"
tmp=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/VimbinerTests.XXXXXXXX")
trap '/bin/rm -rf "$tmp"' EXIT
/usr/bin/xcrun swiftc -swift-version 6 -parse-as-library -D MAPPER_TESTS \
    -target "$(/usr/bin/uname -m)-apple-macos14.0" Vimbiner.swift Checks.swift \
    -o "$tmp/checks"
"$tmp/checks"
echo "Passed 1,441 synthetic keyboard events."
