#!/bin/bash
# Builds dist/Gliding Scroll.app. Set SIGN_IDENTITY to sign with a certificate;
# the default ad-hoc signature loses its Accessibility permission on rebuild.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
app="dist/Gliding Scroll.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/GlidingScroll" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign "${SIGN_IDENTITY:--}" "$app"
echo "Built $app"
