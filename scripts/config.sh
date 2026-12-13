# shellcheck shell=bash
# Sourced by every script: derives paths and identity from the script location and Config/Base.xcconfig.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
XCCONFIG="$ROOT_DIR/Config/Base.xcconfig"
xcconfig_value() { sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\([^[:space:]/]*\).*/\1/p" "$XCCONFIG" | head -1; }
APP_NAME="$(xcconfig_value APP_NAME)"
BUNDLE_ID="$(xcconfig_value BUNDLE_ID)"
[[ -n "$APP_NAME" && -n "$BUNDLE_ID" ]] || { echo "error: APP_NAME or BUNDLE_ID missing in Config/Base.xcconfig" >&2; exit 1; }
PROJECT="$ROOT_DIR/$APP_NAME.xcodeproj"
DERIVED_DATA="$ROOT_DIR/build/DerivedData"
DESTINATION='platform=macOS,arch=arm64'
ARCHIVE="$ROOT_DIR/build/$APP_NAME.xcarchive"
BUILT_APP="$ARCHIVE/Products/Applications/$APP_NAME.app"
ENTITLEMENTS="$ROOT_DIR/Config/$APP_NAME.entitlements"

# Shared helpers for the packaging scripts.
die() { echo "error: $*" >&2; exit 1; }
require_app() { [[ -d "$1" ]] || die "app not found: $1 (run ./scripts/build.sh first)"; }
timestamp() { date +%Y%m%d-%H%M%S; }
