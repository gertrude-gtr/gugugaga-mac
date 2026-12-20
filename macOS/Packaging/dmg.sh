#!/bin/bash
# Repackage an existing app without changing it. No Finder automation or real installation.
set -euo pipefail
if [[ $# != 2 || ! -d "$1/Contents" || "$2" != *.dmg || -e "$2" || -L "$2" ]]; then
  echo "用法：$0 咕咕嘎嘎.app 新文件.dmg" >&2
  exit 2
fi
app=$(cd "$1" && pwd -P)
out=$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")
here=$(cd "$(dirname "$0")" && pwd -P)
python="${GUGU_DMG_PYTHON:-python3}"
"$python" -I -c 'import ds_store, mac_alias' || {
  echo "打包环境见 macOS/Release/README.md" >&2; exit 1
}
tmp=$(mktemp -d /private/tmp/GuguDMG.XXXXXXXX)
volume="$tmp/volume"
mkdir "$volume"
mounted=false
cleanup() {
  if $mounted; then
    hdiutil detach "$volume" || { echo "请手动推出 $volume" >&2; return; }
  fi
  # Never recurse into a live mount, even after an interrupted attach.
  rmdir "$volume" 2>/dev/null || [[ ! -e "$volume" ]] || return
  rm -rf "$tmp"
}
trap cleanup EXIT
version=$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")
codesign --verify --strict "$app"
"$here/artwork.sh" "$tmp" "$app" "$version"
hdiutil create -size 148m -fs HFS+ -volname "咕咕嘎嘎" "$tmp/work.dmg"
attach() {
  mkdir -p "$volume"
  hdiutil attach -nobrowse -noautoopen -owners off -mountpoint "$volume" "$@"
  mounted=true
}
detach() {
  hdiutil detach "$volume"
  mounted=false
}
attach "$tmp/work.dmg"
mkdir -p "$volume/.background" "$volume/.fseventsd"
touch "$volume/.fseventsd/no_log" "$volume/.metadata_never_index"
cp -X "$tmp/Install.tiff" "$volume/.background/"
ditto --norsrc --noextattr "$app" "$volume/咕咕嘎嘎.app"
ln -s /Applications "$volume/Applications"
cp -X "$app/Contents/Resources/Gugu.icns" "$volume/.VolumeIcon.icns"
xcrun SetFile -a C "$volume"
xcrun swift -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" "$here/Bookmark.swift" \
  "$volume/.background/Install.tiff" "$tmp/background.bookmark"
"$python" -I "$here/layout.py" write "$volume" "$tmp/background.bookmark"
detach
hdiutil convert "$tmp/work.dmg" -format UDZO -imagekey zlib-level=9 -o "$tmp/final.dmg"
hdiutil verify "$tmp/final.dmg"
attach -readonly "$tmp/final.dmg"
"$python" -I "$here/layout.py" check "$volume"
mkdir "$tmp/Applications"
ditto --norsrc --noextattr "$volume/咕咕嘎嘎.app" "$tmp/Applications/咕咕嘎嘎.app"
detach
copy="$tmp/Applications/咕咕嘎嘎.app"
diff -qr "$app/Contents" "$copy/Contents"
"$here/../origin.sh" verify "$copy"
if [[ -f "$app/Contents/Resources/Legal/AppRelease.sig" ]]; then
  "$here/../verify.sh" "$copy"
fi
cp -X "$tmp/final.dmg" "$out"
echo "PASS · DMG, read-only mount, installation copy, unmount and integrity"
