#!/bin/bash
# Run against a local build. All mutations use temporary copies and a disposable key.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/GuguReleaseTests.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
app="$tmp/咕咕嘎嘎.app"
ditto --norsrc --noextattr "${1:-$here/../咕咕嘎嘎.app}" "$app"
xcrun swiftc -D TEST_RELEASE -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" \
  "$here/Sources/AppRelease.swift" "$here/Release/Sign.swift" "$here/Tests/ReleaseTests.swift" -o "$tmp/test"
"$tmp/test" "$app" "$tmp/sample.zip"
