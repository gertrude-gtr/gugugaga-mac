#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
output=$(mktemp -d "${TMPDIR:-/tmp}/GuguDemo.XXXXXXXX")
xcrun swiftc -O -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" Sources/Art.swift Sources/Pet.swift Tests/Preview.swift -o "$output/preview"
"$output/preview" "$output/preview.mp4"
cp "$output/preview.mp4" ../动作预览.mp4
