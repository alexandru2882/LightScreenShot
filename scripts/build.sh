#!/usr/bin/env bash
# Unsigned Release archive, arm64 only (plan §7.3). Signing happens in scripts/sign.sh.
# Usage: ./scripts/build.sh
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
mkdir -p "$ROOT_DIR/build"

"$SCRIPT_DIR/check-offline.sh"

xcodebuild archive \
  -project "$PROJECT" -scheme "$APP_NAME" -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$ARCHIVE" \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO

[[ "$(lipo -archs "$BUILT_APP/Contents/MacOS/$APP_NAME")" == "arm64" ]] || { echo "error: not arm64-only" >&2; exit 1; }
"$SCRIPT_DIR/check-offline.sh" "$BUILT_APP"
echo "$BUILT_APP"
