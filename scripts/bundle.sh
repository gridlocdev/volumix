#!/usr/bin/env bash
# Builds Volumix with Xcode's toolchain and wraps it in build/Volumix.app.
# Usage: scripts/bundle.sh [debug|release]
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
APP="build/Volumix.app"

xcrun swift build -c "$CONFIG" --product Volumix
BIN="$(xcrun swift build -c "$CONFIG" --show-bin-path)/Volumix"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Volumix"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/icon.icns "$APP/Contents/Resources/icon.icns"

# Launch at login (SMAppService) needs a signed bundle. Use an Apple developer identity
# when there is one so macOS keeps the login item across rebuilds; else ad-hoc ("-").
IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null \
  | awk -F'"' '/Apple Development|Developer ID Application/ {print $2; exit}')}"
IDENTITY="${IDENTITY:--}"
codesign --force --sign "$IDENTITY" --options runtime --entitlements Resources/Volumix.entitlements "$APP"
echo "Built $APP (signed: $IDENTITY)"
