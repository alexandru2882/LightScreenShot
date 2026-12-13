#!/usr/bin/env bash
# Fails when the offline promise or bundle hygiene breaks (plan §7.3, §3.10):
#   - URLSession, NWConnection, http:// or https:// in App/ or Packages/Core/Sources/
#   - a network entitlement in Config/*.entitlements
#   - an ATS key in App/Info.plist
#   - with a built app as argument: a network entitlement in its signature, or any .h / Credits.rtf inside
# Usage: ./scripts/check-offline.sh [path/to/App.app]
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

SOURCE_DIRS=("$ROOT_DIR/App" "$ROOT_DIR/Packages/Core/Sources")
FORBIDDEN='URLSession|NWConnection|https?://'
# Lines matching this are allowed (e.g. the System Settings deep link is not HTTP).
ALLOWLIST='x-apple\.systempreferences:'
FAILED=0

fail() { echo "error: $*" >&2; FAILED=1; }

HITS="$(grep -rnE --include='*.swift' "$FORBIDDEN" "${SOURCE_DIRS[@]}" | grep -vE "$ALLOWLIST" || true)"
[[ -z "$HITS" ]] || fail "network code or URL in sources:"$'\n'"$HITS"

if grep -l 'network' "$ROOT_DIR"/Config/*.entitlements >/dev/null 2>&1; then
  fail "network entitlement in: $(grep -l 'network' "$ROOT_DIR"/Config/*.entitlements | tr '\n' ' ')"
fi

if grep -q 'NSAppTransportSecurity' "$ROOT_DIR/App/Info.plist"; then
  fail "NSAppTransportSecurity key in App/Info.plist"
fi

APP="${1:-}"
if [[ -n "$APP" ]]; then
  [[ -d "$APP" ]] || { echo "error: app not found: $APP" >&2; exit 1; }
  if codesign -d --entitlements - "$APP" 2>/dev/null | grep -q 'network'; then
    fail "network entitlement in the signature of $APP"
  fi
  STRAY="$(find "$APP" \( -name '*.h' -o -name 'Credits.rtf' \) -print)"
  [[ -z "$STRAY" ]] || fail "stray files in bundle:"$'\n'"$STRAY"
fi

if [[ "$FAILED" -ne 0 ]]; then exit 1; fi
echo "check-offline: OK"
