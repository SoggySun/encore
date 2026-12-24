#!/bin/bash
# Builds the two files for a GitHub release, in dist/:
#   Encore-<version>.dmg              what people download
#   Encore-<version>-macOS-arm64.zip  what the app's own updater downloads (plus its .sig)
# The DMG needs uv (https://docs.astral.sh/uv/), which fetches dmgbuild.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="${APP_NAME:-Encore}"
./build.sh
VERSION="$(defaults read "$PWD/build.noindex/$APP_NAME.app/Contents/Info" CFBundleShortVersionString)"
mkdir -p dist
ZIP="dist/$APP_NAME-$VERSION-macOS-arm64.zip"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "build.noindex/$APP_NAME.app" "$ZIP"
shasum -a 256 "$ZIP"
# Signature for in-app updates (the app only installs zips signed with this key).
KEY="$HOME/.config/encore/update-signing-key"
if [ -f "$KEY" ]; then
  swift scripts/sign_update.swift "$KEY" "$ZIP" > "${ZIP%.zip}.sig"
  echo "Signed ${ZIP%.zip}.sig"
else
  echo "warning: no update signing key at $KEY; in-app updates won't install this release" >&2
fi
echo "Packaged $ZIP"

DMG="dist/$APP_NAME-$VERSION.dmg"
BACKGROUND="$(mktemp -d)/background.tiff"
swift scripts/make_dmg_background.swift "$BACKGROUND"
uvx dmgbuild@2.0.0 -s scripts/dmg_settings.py -D app="build.noindex/$APP_NAME.app" -D background="$BACKGROUND" "$APP_NAME" "$DMG"
echo "Packaged $DMG"
