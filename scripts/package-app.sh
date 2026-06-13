#!/usr/bin/env bash
set -euo pipefail

swift build -c release

APP_PATH=".build/release/Space.app"
CONTENTS_PATH="$APP_PATH/Contents"
MACOS_PATH="$CONTENTS_PATH/MacOS"

rm -rf "$APP_PATH"
mkdir -p "$MACOS_PATH"
cp ".build/release/Space" "$MACOS_PATH/Space"

cat > "$CONTENTS_PATH/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>Space</string>
    <key>CFBundleIdentifier</key>
    <string>app.space.disk</string>
    <key>CFBundleName</key>
    <string>Space</string>
    <key>CFBundleDisplayName</key>
    <string>Space</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

echo "Built $APP_PATH"
