#!/bin/bash
# Apple's ten iconset representations, including 16 pt and Retina variants.
set -euo pipefail
source_png="$(dirname "$0")/Gugu.png"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/GuguIcon.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
setdir="$tmp/Gugu.iconset"
mkdir "$setdir"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    pixels=$((size * scale))
    suffix=""
    if [[ $scale == 2 ]]; then suffix="@2x"; fi
    sips -z "$pixels" "$pixels" "$source_png" \
      --out "$setdir/icon_${size}x${size}${suffix}.png" >/dev/null
  done
done
iconutil -c icns "$setdir" -o "$1"
