#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
output=$(mktemp -d "${TMPDIR:-/tmp}/GuguTests.XXXXXXXX")
xcrun swiftc -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" Sources/Pet.swift Sources/Pranks.swift Sources/Props.swift Sources/Mind.swift Sources/Companionship.swift Sources/Art.swift Sources/Characters.swift Sources/PetLibrary.swift ../skills/pet-forge/scripts/PetPackage.swift Sources/Penguin.swift Sources/PointerRide.swift Tests/Lightweight.swift Tests/CompanionTests.swift Tests/CharacterTests.swift Tests/PackageTests.swift Tests/PrankTests.swift Sources/Cues.swift Sources/VoiceClip.swift Tests/Behavior.swift -o "$output/check"
"$output/check"
