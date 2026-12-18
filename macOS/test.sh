#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
output=$(mktemp -d "${TMPDIR:-/tmp}/GuguTests.XXXXXXXX")
xcrun swiftc -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" Sources/Pet.swift Sources/Cues.swift Sources/VoiceClip.swift Tests/Behavior.swift -o "$output/check"
"$output/check"
