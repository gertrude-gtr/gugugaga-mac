#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
output=$(mktemp -d "${TMPDIR:-/tmp}/GuguDemo.XXXXXXXX")
xcrun swiftc -O -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" Sources/Art.swift Sources/Characters.swift Sources/PetLibrary.swift ../skills/pet-forge/scripts/PetPackage.swift Sources/Penguin.swift Sources/Pet.swift Sources/Pranks.swift Sources/Props.swift Sources/Mind.swift Sources/Companionship.swift Tests/Preview.swift -o "$output/preview"
"$output/preview" "$output/preview.mp4" "$@"
if [[ "${1:-}" == --sneak ]]; then
  cp "$output/preview.mp4" ../偷偷搞事预览.mp4
elif [[ "${1:-}" == --levels ]]; then
  cp "$output/preview.mp4" ../三档调皮预览.mp4
elif [[ "${1:-}" == --pranks ]]; then
  cp "$output/preview.mp4" ../恶作剧预览.mp4
elif [[ "${1:-}" == --penguin ]]; then
  cp "$output/preview.mp4" ../企鹅动作预览.mp4
elif [[ "${1:-}" == --mischief ]]; then
  cp "$output/preview.mp4" ../抓包预览.mp4
else
  cp "$output/preview.mp4" ../动作预览.mp4
fi
