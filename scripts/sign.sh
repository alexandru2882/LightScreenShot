#!/usr/bin/env bash
# Signs the built app with hardened runtime and the sandbox entitlements (plan §7.3, §7.4).
# Usage: ./scripts/sign.sh [path/to/App.app]          (default: the archive from ./scripts/build.sh)
# Env:
#   SIGN_MODE      adhoc | selfsigned | developer-id   (default: selfsigned)
#   SIGN_IDENTITY  certificate name; required for selfsigned and developer-id
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

APP="${1:-$BUILT_APP}"
MODE="${SIGN_MODE:-selfsigned}"
NESTED_CODE_DIRS=(Frameworks PlugIns XPCServices Library/LoginItems Helpers)

require_identity() {
  [[ -n "${SIGN_IDENTITY:-}" ]] && return 0
  cat >&2 <<EOF
error: SIGN_MODE=$MODE needs SIGN_IDENTITY (the name of a code-signing certificate in your keychain).
  Self-signed: create one once in Keychain Access > Certificate Assistant > Create a Certificate
  (Certificate Type: Code Signing), then run for example:
    SIGN_MODE=selfsigned SIGN_IDENTITY="$APP_NAME Local Signing" ./scripts/sign.sh
  No certificate: SIGN_MODE=adhoc ./scripts/sign.sh   (Screen Recording must be re-granted after each build)
EOF
  exit 1
}

# SwiftPM dependencies link statically and resource bundles hold no code, so nothing nested is
# expected. If that changes, sign the nested code inside-out first; never use --deep.
refuse_nested_code() {
  local dir
  for dir in "${NESTED_CODE_DIRS[@]}"; do
    [[ ! -e "$APP/Contents/$dir" ]] || die "nested code in $APP/Contents/$dir: sign it inside-out before the app"
  done
}

require_app "$APP"
[[ -f "$ENTITLEMENTS" ]] || die "entitlements not found: $ENTITLEMENTS"

case "$MODE" in
  adhoc)        IDENTITY="-";                TIMESTAMP="--timestamp=none" ;;
  selfsigned)   require_identity; IDENTITY="$SIGN_IDENTITY"; TIMESTAMP="--timestamp=none" ;;  # stable requirement: TCC grant survives rebuilds
  developer-id) require_identity; IDENTITY="$SIGN_IDENTITY"; TIMESTAMP="--timestamp" ;;
  *) die "unknown SIGN_MODE=$MODE (use adhoc, selfsigned or developer-id)" ;;
esac

refuse_nested_code
echo "Signing $APP (SIGN_MODE=$MODE)"
codesign --force --options runtime "$TIMESTAMP" --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$APP"
codesign --verify --strict --verbose=2 "$APP"

if codesign -d --entitlements - "$APP" 2>/dev/null | grep -q 'network'; then
  die "network entitlement present in the signature"
fi
"$SCRIPT_DIR/check-offline.sh" "$APP"

if [[ "$MODE" == "adhoc" ]]; then
  echo "note: ad-hoc signatures change on every build; macOS will ask for Screen Recording again."
  echo "      Reset a stale grant with ./scripts/reset-tcc.sh"
fi
echo "$APP"
