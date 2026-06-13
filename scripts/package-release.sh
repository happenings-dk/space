#!/usr/bin/env bash
set -euo pipefail

VERSION="${SPACE_VERSION:-0.1.0}"
GITHUB_REPO="${SPACE_GITHUB_REPO:-happenings-dk/space}"
DIST_DIR=".build/dist"
APP_DIR=".build/release/Space.app"
ZIP_PATH="${DIST_DIR}/Space-${VERSION}.zip"
UPDATE_JSON="${DIST_DIR}/update.json"

SPACE_VERSION="$VERSION" SPACE_GITHUB_REPO="$GITHUB_REPO" scripts/package-app.sh

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"
COPYFILE_DISABLE=1 /usr/bin/ditto -c -k --norsrc --keepParent "$APP_DIR" "$ZIP_PATH"

cat > "$UPDATE_JSON" <<JSON
{
  "version": "${VERSION}",
  "download_url": "https://github.com/${GITHUB_REPO}/releases/download/v${VERSION}/Space-${VERSION}.zip"
}
JSON

echo "Release assets:"
echo "  $ZIP_PATH"
echo "  $UPDATE_JSON"
echo
echo "Create a GitHub release:"
echo "  gh release create v${VERSION} $ZIP_PATH $UPDATE_JSON --title v${VERSION} --notes \"Space ${VERSION}\""
