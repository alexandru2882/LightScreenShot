#!/usr/bin/env bash
# Builds a drag-to-Applications DMG from the (signed) app (plan §7.3).
# Every output name carries a timestamp, so nothing is overwritten; the staging folder is left in place.
# Usage: ./scripts/package-dmg.sh [path/to/App.app]   (default: the archive from ./scripts/build.sh)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

APP="${1:-$BUILT_APP}"
require_app "$APP"
codesign --verify --strict "$APP" 2>/dev/null \
  || echo "warning: $APP is not validly signed; run ./scripts/sign.sh first for an installable DMG" >&2

VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "$APP/Contents/Info.plist")"
STAMP="$(timestamp)"
STAGING="$ROOT_DIR/build/dmg-staging-$STAMP"
DMG="$ROOT_DIR/build/$APP_NAME-$VERSION-arm64-$STAMP.dmg"
[[ ! -e "$STAGING" && ! -e "$DMG" ]] || die "output already exists for stamp $STAMP; re-run in a second"

mkdir -p "$STAGING"
ditto "$APP" "$STAGING/$APP_NAME.app"
ln -s /Applications "$STAGING/Applications"   # macOS system location, required for drag-to-install (§7.1)
hdiutil create -volname "$APP_NAME $VERSION" -srcfolder "$STAGING" -fs HFS+ -format UDZO "$DMG"
hdiutil verify "$DMG"
echo "$DMG"
