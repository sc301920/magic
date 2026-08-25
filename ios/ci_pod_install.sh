#!/usr/bin/env bash
# Codemagic / CI：在 flutter build ipa 之前执行，避免 Podfile.lock 与 Pods 缓存不一致。
set -euo pipefail

cd "$(dirname "$0")/.."

flutter pub get

cd ios
rm -rf Pods Podfile.lock .symlinks
pod install --repo-update

echo "Pods installed; Podfile.lock generated."
