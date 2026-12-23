#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/gugu-compiler-cache"
stage=$(mktemp -d "${TMPDIR:-/tmp}/Gugu.XXXXXXXX")
destination="$stage/咕咕嘎嘎.app"
bundle="$destination/Contents"
legal="$bundle/Resources/Legal"
mkdir -p "$legal/LICENSES"
cp -X ../LICENSE ../ASSETS.md "$legal/"
cp -X ../LICENSES/PolyForm-Noncommercial-1.0.0.txt "$legal/LICENSES/"
mkdir -p "$bundle/MacOS" "$bundle/Resources/Art"
mkdir -p "$bundle/Resources/Voice/penguin"
# Keep unlisted local recordings and artwork out of the signed bundle.
for folder in Voice Voice/penguin; do
  cp -X "$folder"/{hello,happy,question,grumpy,cheeky,surprised,upset,relieved}.wav "$bundle/Resources/$folder/"
done
mkdir -p "$bundle/Resources/Penguin"
cp -X Penguin/{0..12}.png "$bundle/Resources/Penguin/"
cp -X Info.plist "$bundle/"
cp -X Packaging/Gugu.icns "$bundle/Resources/"
# Sheets 01 and 05 are retained only for the source design previews.
cp -X ../造型素材/{02-抢光标-接电话-扮小猪,03-头顶小猪,04-藏光标}.png \
  ../造型素材/{06-爬窗-坐下-惊讶,07-待机-眨眼-落地-打盹,08-轻碰鼻尖,09-迈步}.png \
  ../造型素材/{10-爬窗转身,11-偷光标和拖鞋来电,12-表情和缓冲,13-猪鼻子}.png \
  ../造型素材/{14-咕咕的表情,15-摔个屁股墩,16-捡鞋与起身,17-鬼脸和躲猫猫,18-失重和喷嚏,19-交替爬窗}.png \
  "$bundle/Resources/Art/"
# Preserve the original media bytes and their existing provenance metadata.
./origin.sh sources > "$legal/Sources.sha256"
./origin.sh manifest "$destination" > "$legal/Origin.sha256"
./origin.sh mark "$destination" > "$stage/Origin.txt"
xcrun swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx13.0" \
  -module-cache-path "$CLANG_MODULE_CACHE_PATH" Sources/*.swift ../skills/pet-forge/scripts/PetPackage.swift \
  -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __gugu_origin -Xlinker "$stage/Origin.txt" \
  -o "$bundle/MacOS/Gugu"
codesign --force --sign - "$destination"
./origin.sh verify "$destination"
plutil -lint "$bundle/Info.plist"
out="${GUGU_OUTPUT_DIR:-..}"
mkdir -p "$out"
if [[ -d "$out/咕咕嘎嘎.app" ]]; then
  mv "$out/咕咕嘎嘎.app" "$stage/previous.app"
fi
ditto --norsrc --noextattr "$destination" "$out/咕咕嘎嘎.app"
ditto -c -k --norsrc --keepParent "$destination" "$out/咕咕嘎嘎-mac.zip"
./origin.sh verify "$out/咕咕嘎嘎.app" >/dev/null
