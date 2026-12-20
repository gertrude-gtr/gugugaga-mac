#!/bin/bash
# Offline packaging and inspection. Never run code from the inspected app.
set -euo pipefail
export LC_ALL=C
project='https://github.com/gertrude-gtr/gugugaga-mac'
prefix="GUGU-ORIGIN/1|1501697327|$project|PolyForm-Noncommercial-1.0.0"
index=Resources/Legal/Origin.sha256
sources=Resources/Legal/Sources.sha256

fail() { echo "$*" >&2; exit 1; }
digest() { /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}'; }

# Relative, reproducible paths. Never include an account, machine or checkout path.
manifest() (
  cd "$1/Contents"
  local icons=()
  if [[ -f Resources/Gugu.icns ]]; then icons=(Resources/Gugu.icns); fi
  /usr/bin/shasum -a 256 Info.plist Resources/Legal/{LICENSE,ASSETS.md,Sources.sha256} \
    Resources/Legal/LICENSES/PolyForm-Noncommercial-1.0.0.txt \
    ${icons[@]+"${icons[@]}"} Resources/{Art,Penguin}/*.png Resources/Voice/*.wav Resources/Voice/penguin/*.wav
)

mark() {
  local version hash
  version=$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$1/Contents/Info.plist")
  [[ "$version" =~ ^[0-9]+(\.[0-9]+){1,3}$ ]] || fail "无效的应用版本"
  hash=$(digest < "$1/Contents/$index")
  printf '%s|%s|%s\n' "$prefix" "$version" "$hash"
}

# This project builds one native architecture. Read only the designated Mach-O section.
read_mark() {
  local binary="$1" fields offset size line
  [[ -f "$binary" && ! -L "$binary" ]] || fail "请选择普通可执行文件"
  fields=$(xcrun otool -l "$binary" | /usr/bin/awk '
    $1 == "sectname" { target = ($2 == "__gugu_origin"); size = "" }
    target && $1 == "segname" { target = ($2 == "__TEXT") }
    target && $1 == "size" { size = $2 }
    target && $1 == "offset" { print $2, size; target = 0 }')
  [[ "$fields" =~ ^([0-9]+)\ (0x[0-9a-fA-F]{1,16})$ ]] || fail "没有找到唯一的咕咕嘎嘎来源标记"
  offset=${BASH_REMATCH[1]}
  size=$((BASH_REMATCH[2]))
  (( size > 0 && size < 512 )) || fail "来源标记长度异常"
  line=$(/bin/dd if="$binary" bs=1 skip="$offset" count="$size" 2>/dev/null)
  [[ $((${#line} + 1)) == "$size" && "$line" == "$prefix|"* &&
     "${line#"$prefix|"}" =~ ^[0-9]+(\.[0-9]+){1,3}\|[0-9a-f]{64}$ ]] || fail "来源标记格式不符"
  printf '%s\n' "$line"
}

verify() {
  local bundle="$1" actual current expected
  [[ -d "$bundle/Contents" ]] || fail "请选择 .app 应用"
  actual=$(read_mark "$bundle/Contents/MacOS/Gugu")
  /usr/bin/codesign --verify --strict "$bundle" || fail "应用签名或资源校验失败"
  current=$(manifest "$bundle" | digest)
  expected=$(mark "$bundle")
  [[ "$actual" == "$expected" && "${actual##*|}" == "$current" ]] || fail "来源标记与资源清单不匹配"
  printf '项目来源标记、资源清单和本地签名一致\n%s\n' "$actual"
}

case "${1:-}" in
  sources)
    cd "$(dirname "$0")/.."
    /usr/bin/shasum -a 256 macOS/Sources/*.swift skills/pet-forge/scripts/PetPackage.swift
    ;;
  manifest) manifest "$2" ;;
  mark) mark "$2" ;;
  read) read_mark "$2" ;;
  verify) verify "$2" ;;
  match)
    [[ $# == 3 && -f "$3" && ! -L "$3" ]] || fail "请提供参考应用和要比对的普通文件"
    verify "$2" >/dev/null
    hash=$(digest < "$3")
    /usr/bin/grep -h "^$hash  " "$2/Contents/$index" "$2/Contents/$sources" || fail "未匹配到内容完全相同的文件"
    ;;
  *) echo "用法：$0 verify 应用.app | read 可执行文件 | match 参考应用.app 待比对文件" >&2; exit 2 ;;
esac
