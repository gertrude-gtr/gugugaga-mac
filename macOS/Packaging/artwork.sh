#!/bin/bash
set -euo pipefail
# Usage: artwork.sh OUTPUT_DIRECTORY (--guide | ABSOLUTE_APP_PATH VERSION)
out=$(cd "$1" && pwd)
shift
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/GuguArt.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" \
  Sources/{Art,Characters,Penguin,Pet,Pranks,Props,Mind}.swift \
  ../skills/pet-forge/scripts/PetPackage.swift Packaging/Artwork.swift -o "$tmp/draw"
"$tmp/draw" "$out" "$@"
if [[ "$1" != --guide ]]; then
  tiffutil -cathidpicheck "$out/Install1.png" "$out/Install2.png" -out "$out/Install.tiff"
fi
