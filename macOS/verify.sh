#!/bin/bash
# Public, offline verifier. No Keychain, extraction or code execution from the target.
set -euo pipefail
[[ $# == 1 ]] || { echo "用法：$0 桌宠.app 或 $0 安装包.dmg / .zip（同目录需有对应的 .sig）" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/GuguVerify.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -module-cache-path "${TMPDIR:-/tmp}/gugu-compiler-cache" \
  "$here/Sources/AppRelease.swift" "$here/Release/Verify.swift" -o "$tmp/verify"
"$tmp/verify" "$1"
