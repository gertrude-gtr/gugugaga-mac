#!/bin/bash
set -euo pipefail
work=$(mktemp -d "${TMPDIR:-/tmp}/PetForgeSign.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
src=$(dirname "$0")
xcrun swiftc -parse-as-library -D PETFORGE_SIGNER "$src/PetPackage.swift" "$src/Sign.swift" -o "$work/PetForgeSign"
"$work/PetForgeSign" "$@"
