#!/usr/bin/env bash
# Codemagic / CI：在 flutter build ipa 之前执行。
set -euo pipefail

cd "$(dirname "$0")/.."

flutter config --no-enable-swift-package-manager || true
flutter pub get

cd ios
rm -rf Pods Podfile.lock .symlinks Flutter/Flutter.podspec
pod install --repo-update

test -f Podfile.lock
test -f Pods/Manifest.lock
echo "OK: Podfile.lock and Manifest.lock present."
