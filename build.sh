#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

CONFIG="${1:-release}"
APP="dist/Spacebar.app"

echo "==> building ($CONFIG)"
swift build -c "$CONFIG"

BIN="$(swift build -c "$CONFIG" --show-bin-path)/Spacebar"

echo "==> assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Spacebar"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/Spacebar.icns "$APP/Contents/Resources/Spacebar.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "==> signing (ad-hoc)"
codesign --force --sign - "$APP"

echo "==> done: $APP"
echo "    open $APP"
