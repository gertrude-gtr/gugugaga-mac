#!/bin/bash
# Local only. Use a reviewed commit and an empty destination. Never publish from here.
set -euo pipefail
[[ $# == 1 && -n "$1" && ! -e "$1" && ! -L "$1" ]] || {
  echo "用法：$0 新目录（不会覆盖已有文件）" >&2; exit 2
}
case "$1" in /*) out="$1" ;; *) out="$PWD/$1" ;; esac
cd "$(dirname "$0")/.."
"${GUGU_DMG_PYTHON:-python3}" -I -c 'import ds_store, mac_alias' || {
  echo "请先按 macOS/Release/README.md 准备 DMG 打包环境。" >&2; exit 1
}
commit=$(git rev-parse --verify HEAD)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/GuguRelease.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/project" "$tmp/files"
git archive --format=zip --prefix=gugugaga-code/ -o "$tmp/files/gugugaga-code.zip" "$commit" \
  LICENSE LICENSES/PolyForm-Noncommercial-1.0.0.txt ASSETS.md \
  'macOS/Sources/*.swift' 'macOS/Tests/*.swift' 'macOS/*.sh' macOS/Release \
  'macOS/Packaging/*.swift' 'macOS/Packaging/*.sh' macOS/Packaging/layout.py macOS/Packaging/requirements.txt \
  macOS/Info.plist macOS/造型预览.html skills/pet-forge/scripts/PetPackage.swift
# Build only committed files. No untracked artwork, personal recordings or local scripts.
git archive "$commit" -- macOS 造型素材 LICENSE LICENSES ASSETS.md \
  skills/pet-forge/scripts/PetPackage.swift skills/pet-forge/examples/pip/Pip.pet \
  skills/pet-forge/LICENSE | /usr/bin/tar -x -C "$tmp/project"
cd "$tmp/project"
version=$(plutil -extract CFBundleShortVersionString raw -o - macOS/Info.plist)
[[ "$version" =~ ^[0-9]+(\.[0-9]+){2}$ ]] || exit 1
name="gugugaga-$version-mac-$(uname -m).zip"
app="$tmp/build/咕咕嘎嘎.app"
echo "准备本地签名 · $commit · $name"
GUGU_OUTPUT_DIR="$tmp/build" ./macOS/build.sh
xcrun swiftc -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" \
  macOS/Sources/AppRelease.swift macOS/Release/Sign.swift -o "$tmp/GuguReleaseSign"
"$tmp/GuguReleaseSign" "$app" "$tmp/files/$name"
./macOS/verify.sh "$tmp/files/$name"
./macOS/verify.sh "$tmp/files/${name%.zip}.dmg"
ditto -x -k "$tmp/files/$name" "$tmp/unpacked"
copy="$tmp/unpacked/咕咕嘎嘎.app"
./macOS/verify.sh "$copy"
./macOS/origin.sh verify "$copy"
cp macOS/Release/app-ed25519.pem "$tmp/files/"
cp "$copy/Contents/Resources/Legal/"{Origin,Sources}.sha256 "$tmp/files/"
./macOS/origin.sh read "$copy/Contents/MacOS/Gugu" > "$tmp/files/Origin.txt"
cp skills/pet-forge/examples/pip/Pip.pet "$tmp/files/"
cp skills/pet-forge/LICENSE "$tmp/files/PetForge-LICENSE.txt"
printf '%s\n' "$commit" > "$tmp/files/Commit.txt"
(
  cd "$tmp/files"
  shasum -a 256 ./* > SHA256SUMS
  shasum -a 256 -c SHA256SUMS
)
mkdir "$out"
cp -X "$tmp/files/"* "$out/"
echo "已生成本地文件 · $out"
