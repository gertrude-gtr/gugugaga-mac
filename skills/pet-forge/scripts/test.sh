#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != --desktop ) ]]; then
  echo "Usage: scripts/test.sh [--desktop]" >&2
  exit 2
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/PetForge.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/PetForge-swift-cache}"
xcrun swiftc -warnings-as-errors "$PWD/scripts/inspect.swift" -o "$work/inspect"
inspect="$work/inspect"
example=examples/pip

expect_exit() {
  local expected=$1 actual=0
  shift
  "$@" > "$work/out.json" 2> "$work/err" || actual=$?
  if [[ "$expected" != "$actual" ]]; then
    cat "$work/err" >&2
    echo "Expected $expected, got $actual for $*" >&2
    exit 1
  fi
}

check_json() {
  local actual
  actual=$(plutil -extract "$1" raw -o - "$work/out.json")
  if [[ "$actual" != "$2" ]]; then
    echo "Expected $1 = $2, got $actual" >&2
    exit 1
  fi
}

# Exercise a fresh render, published sheet, synchronized HTML and timing.
mkdir "$work/frames"
xcrun swift scripts/draw-pip.swift "$work/frames"
expect_exit 2 xcrun swift scripts/draw-pip.swift "$work/frames"
expect_exit 0 "$inspect" 4 3 --timing "$example/timing.json" --strict \
  --html "$work/proof.html" "$example/sneeze.png" "$work/frames/sneeze.png"
check_json durationsMS.9 500
check_json sheets.1.cells.11.index 12
for sheet in 0 1; do
  for i in {0..11}; do
    gap=19
    if [[ $i == 4 ]]; then gap=22; elif [[ $i == 5 ]]; then gap=30; fi
    check_json "sheets.$sheet.cells.$i.bottomGap" "$gap"
  done
done
grep -q 'iVBORw0KGgo' "$work/proof.html"
if grep -q '"source"' "$work/out.json"; then echo "Unexpected image in JSON" >&2; exit 1; fi
cp "$work/proof.html" "$work/before"
expect_exit 2 "$inspect" 1 1 --html "$work/proof.html" "$example/reference.png"
cmp "$work/proof.html" "$work/before"
expect_exit 0 "$inspect" 1 1 --strict "$example/reference.png"
check_json sheets.0.width 480

# A generated 17 × 11 PNG with alpha 54 at (1,1), alpha 255 at (2,2),
# an empty tile, an opaque rectangle and a single pixel touching the bottom.
base64 -D > "$work/<tag> 样本.png" <<'DATA'
iVBORw0KGgoAAAANSUhEUgAAABEAAAALCAYAAACZIGYHAAAAAXNSR0IArs4c6QAAADhlWElmTU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAAqACAAQAAAABAAAAEaADAAQAAAABAAAACwAAAACHCz4YAAAAKUlEQVQoFWNgoCIwo5ZZ/6ll0MCZwwi0mpA3QGrwAia8skRKjhqCGREApjEDQKgj5yIAAAAASUVORK5CYII=
DATA
expect_exit 1 "$inspect" 2 2 --html "$work/flags.html" --strict "$work/<tag> 样本.png"
check_json sheets.0.cells.0.bounds.0 2
check_json sheets.0.cells.0.bottomGap 2
check_json sheets.0.cells.1.flags.0 empty
check_json sheets.0.cells.2.flags.0 opaque
check_json sheets.0.cells.3.flags.0 edge
check_json sheets.0.cells.3.tile.2 9
check_json sheets.0.cells.3.tile.3 6
grep -Fq '\u003ctag>' "$work/flags.html"

echo '[19]' > "$work/short.json"
expect_exit 2 "$inspect" 1 1 --timing "$work/short.json" "$example/reference.png"
expect_exit 2 "$inspect" 1 1 --timing "$example/timing.json" "$example/reference.png"
expect_exit 2 "$inspect" 4 3 "$example/pip.gif"
expect_exit 2 "$inspect" 0 1 "$example/reference.png"
expect_exit 2 "$inspect" 4 3 --desktop "$example/sneeze.png" "$example/sneeze.png"
# Normal packers must never mint an official badge. The signed example must
# contain precisely the same public assets and manifest as an unsigned build.
scripts/pack.sh "$example/manifest.json" "$example/sneeze.png" "$work/Pip.pet"
scripts/pack.sh "$work/Pip.pet" | grep -F '社区'
scripts/pack.sh "$example/Pip.pet" | grep -F '官方签名'
# The publisher tool must compile and refuse already signed input before any
# Keychain request. Tests and normal builds never need the release key.
xcrun swiftc -parse-as-library -warnings-as-errors -D PETFORGE_SIGNER \
  scripts/PetPackage.swift scripts/Sign.swift -o "$work/signer"
expect_exit 2 "$work/signer" "$example/Pip.pet" "$work/duplicate.pet"
grep -Fq '输入已带有签名' "$work/err"
test ! -e "$work/duplicate.pet"
plutil -remove signature -o "$work/unsigned.json" "$example/Pip.pet"
plutil -convert xml1 -o "$work/unsigned.plist" "$work/unsigned.json"
plutil -convert xml1 -o "$work/rebuilt.plist" "$work/Pip.pet"
cmp "$work/unsigned.plist" "$work/rebuilt.plist"
expect_exit 2 scripts/pack.sh "$example/manifest.json" "$example/sneeze.png" "$work/Pip.pet"
expect_exit 2 scripts/pack.sh "$example/timing.json"
echo "PetForge checks passed"
if [[ ${1:-} == --desktop ]]; then
  "$inspect" 4 3 --smoke-test --strict --timing "$example/timing.json" "$example/sneeze.png" >/dev/null
  echo "Pip completed the desktop preview"
fi
