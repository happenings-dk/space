#!/usr/bin/env bash
set -euo pipefail

swift build -c release

VERSION="${SPACE_VERSION:-0.1.0}"
BUILD_NUMBER="${SPACE_BUILD:-1}"
GITHUB_REPO="${SPACE_GITHUB_REPO:-happenings-dk/space}"

APP_PATH=".build/release/Space.app"
CONTENTS_PATH="$APP_PATH/Contents"
MACOS_PATH="$CONTENTS_PATH/MacOS"

rm -rf "$APP_PATH"
mkdir -p "$MACOS_PATH"
cp ".build/release/Space" "$MACOS_PATH/Space"

cat > "$CONTENTS_PATH/Info.plist" <<PLIST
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
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>SpaceGitHubRepository</key>
    <string>${GITHUB_REPO}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright 2026 happenings-dk</string>
</dict>
</plist>
PLIST

chmod +x "$MACOS_PATH/Space"

echo "Built $APP_PATH"
