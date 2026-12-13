#!/usr/bin/env bash
# Notarizes and staples the app or the newest DMG (plan §7.3). Developer ID only; any other
# SIGN_MODE prints a message and exits 0, so `make dist` works for ad-hoc and self-signed builds.
# Usage: ./scripts/notarize.sh app|dmg
# Env: SIGN_MODE (must be developer-id), SIGN_IDENTITY (for the DMG), NOTARY_PROFILE
#      (keychain profile from `xcrun notarytool store-credentials`).
# On failure, read the log: xcrun notarytool log <submission-id> --keychain-profile "$NOTARY_PROFILE"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

MODE="${SIGN_MODE:-selfsigned}"
if [[ "$MODE" != "developer-id" ]]; then
  echo "skip: notarization needs SIGN_MODE=developer-id (current: $MODE)"
  exit 0
fi
TARGET="${1:-}"
[[ "$TARGET" == "app" || "$TARGET" == "dmg" ]] || die "usage: ./scripts/notarize.sh app|dmg"
PROFILE="${NOTARY_PROFILE:-}"
[[ -n "$PROFILE" ]] || die "set NOTARY_PROFILE (create it with: xcrun notarytool store-credentials)"

notarize_app() {
  require_app "$BUILT_APP"
  local zip
  zip="$ROOT_DIR/build/$APP_NAME-notarize-$(timestamp).zip"
  ditto -c -k --keepParent "$BUILT_APP" "$zip"
  xcrun notarytool submit "$zip" --keychain-profile "$PROFILE" --wait
  xcrun stapler staple "$BUILT_APP"
  echo "notarized: $BUILT_APP (upload zip left at $zip)"
}

newest_dmg() {
  local newest="" candidate
  for candidate in "$ROOT_DIR"/build/"$APP_NAME"-*.dmg; do
    [[ -f "$candidate" ]] || continue
    if [[ -z "$newest" || "$candidate" -nt "$newest" ]]; then newest="$candidate"; fi
  done
  [[ -n "$newest" ]] || die "no DMG in build/ (run ./scripts/package-dmg.sh)"
  echo "$newest"
}

notarize_dmg() {
  [[ -n "${SIGN_IDENTITY:-}" ]] || die "set SIGN_IDENTITY to sign the DMG"
  local dmg
  dmg="$(newest_dmg)"
  codesign --force --timestamp --sign "$SIGN_IDENTITY" "$dmg"
  xcrun notarytool submit "$dmg" --keychain-profile "$PROFILE" --wait
  xcrun stapler staple "$dmg"
  spctl -a -t open --context context:primary-signature -vv "$dmg"
  echo "notarized: $dmg"
}

if [[ "$TARGET" == "app" ]]; then notarize_app; else notarize_dmg; fi
