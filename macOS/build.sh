#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/gugu-compiler-cache"
stage=$(mktemp -d "${TMPDIR:-/tmp}/Gugu.XXXXXXXX")
destination="$stage/咕咕嘎嘎.app"
bundle="$destination/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources/Art"
mkdir -p "$bundle/Resources/Voice/penguin"
cp -X Voice/penguin/*.wav "$bundle/Resources/Voice/penguin/"
cp -X Voice/*.wav "$bundle/Resources/Voice/"
mkdir -p "$bundle/Resources/Penguin"
cp -X Penguin/*.png "$bundle/Resources/Penguin/"
cp -X Info.plist "$bundle/"
# Sheets 01 and 05 are retained only for the source design previews.
cp -X ../造型素材/{0[2346789],1[0-8]}-*.png "$bundle/Resources/Art/"
xcrun swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx13.0" -module-cache-path "$CLANG_MODULE_CACHE_PATH" Sources/*.swift -o "$bundle/MacOS/Gugu"
codesign --force --sign - "$destination"
codesign --verify --strict "$destination"
plutil -lint "$bundle/Info.plist"
out="${GUGU_OUTPUT_DIR:-..}"
mkdir -p "$out"
if [[ -d "$out/咕咕嘎嘎.app" ]]; then
  mv "$out/咕咕嘎嘎.app" "$stage/previous.app"
fi
ditto --norsrc --noextattr "$destination" "$out/咕咕嘎嘎.app"
ditto -c -k --norsrc --keepParent "$destination" "$out/咕咕嘎嘎-mac.zip"
codesign --verify "$out/咕咕嘎嘎.app"
