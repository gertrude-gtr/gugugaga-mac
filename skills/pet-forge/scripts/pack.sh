#!/bin/bash
set -euo pipefail
work=$(mktemp -d "${TMPDIR:-/tmp}/PetForgePack.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
xcrun swiftc -parse-as-library -D PETFORGE_CLI "$(dirname "$0")/PetPackage.swift" -o "$work/pack"
"$work/pack" "$@"
