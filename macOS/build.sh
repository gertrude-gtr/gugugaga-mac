#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/gugu-compiler-cache"
stage=$(mktemp -d "${TMPDIR:-/tmp}/Gugu.XXXXXXXX")
destination="$stage/咕咕嘎嘎.app"
bundle="$destination/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources/Art"
mkdir -p "$bundle/Resources/Voice"
cp -X Voice/*.wav "$bundle/Resources/Voice/"
cp -X Info.plist "$bundle/"
cp -X ../造型素材/*.png "$bundle/Resources/Art/"
xcrun swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx13.0" -module-cache-path "$CLANG_MODULE_CACHE_PATH" Sources/*.swift -o "$bundle/MacOS/Gugu"
codesign --force --sign - "$destination"
codesign --verify --strict "$destination"
plutil -lint "$bundle/Info.plist"
ditto --norsrc --noextattr "$destination" "../咕咕嘎嘎.app"
ditto -c -k --norsrc --keepParent "$destination" "../咕咕嘎嘎-mac.zip"
codesign --verify "../咕咕嘎嘎.app"
