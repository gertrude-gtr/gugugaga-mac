#!/bin/bash
# Run after build.sh. All changes, including ad-hoc signing, are on a disposable copy.
set -euo pipefail
cd "$(dirname "$0")/.."
app=${1:-咕咕嘎嘎.app}
inspect=./macOS/origin.sh
tmp=$(mktemp -d "${TMPDIR:-/tmp}/GuguOrigin.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
reject() {
  if "$@" >"$tmp/out" 2>&1; then
    echo "Unexpected match: $*" >&2
    exit 1
  fi
}
"$inspect" verify "$app"
bundle="$app/Contents"
resources="$bundle/Resources"
cmp "$resources/Gugu.icns" macOS/Packaging/Gugu.icns
[[ $(plutil -extract CFBundleIconFile raw -o - "$bundle/Info.plist") == Gugu.icns ]]
"$inspect" sources | cmp - "$resources/Legal/Sources.sha256"
# None of these resource files are rewritten, including original PNG metadata.
for file in "$resources"/Art/*.png; do cmp "$file" "造型素材/${file##*/}"; done
for file in "$resources"/Penguin/*.png "$resources"/Voice/{,penguin/}*.wav; do
  cmp "$file" "macOS/${file#"$resources/"}"
done
cp "$bundle/MacOS/Gugu" "$tmp/renamed"
"$inspect" read "$tmp/renamed" | grep -F 'GUGU-ORIGIN/1|' >/dev/null
reject "$inspect" read /usr/bin/true
for file in macOS/Sources/main.swift macOS/Penguin/0.png macOS/Voice/happy.wav; do
  cp "$file" "$tmp/file"
  "$inspect" match "$app" "$tmp/file" | grep -F "${file##*/}" >/dev/null
  printf 'changed' >> "$tmp/file"
  reject "$inspect" match "$app" "$tmp/file"
done
copy="$tmp/renamed.app"
ditto --norsrc --noextattr "$app" "$copy"
"$inspect" verify "$copy" >/dev/null
printf 'changed' >> "$copy/Contents/Resources/Legal/LICENSE"
reject "$inspect" verify "$copy"
# Recreating the resource inventory and re-signing alone must not pass.
"$inspect" manifest "$copy" > "$copy/Contents/Resources/Legal/Origin.sha256"
codesign --force --sign - "$copy" 2>/dev/null
codesign --verify --strict "$copy"
reject "$inspect" verify "$copy"
grep -F '来源标记与资源清单不匹配' "$tmp/out" >/dev/null
echo 'PASS · source, media, rename, unrelated binary, changed file, repack and local re-signing'
