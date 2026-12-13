#!/usr/bin/env bash
# Core unit tests (SwiftPM), then the app's unit + integration tests with xcodebuild (plan §7.3).
# Usage:
#   ./scripts/test.sh          Core + AppTests (+ CoreTests inside xcodebuild); UI tests skipped
#   ./scripts/test.sh --ui     also run AppUITests (needs Accessibility / automation approval)
# Each run writes a new timestamped result bundle under build/; old bundles are left in place.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
mkdir -p "$ROOT_DIR/build"

SKIP=(-skip-testing:AppUITests)
if [[ "${1:-}" == "--ui" ]]; then SKIP=(); fi

"$SCRIPT_DIR/test-core.sh"

RESULT="$ROOT_DIR/build/TestResults-$(date +%Y%m%d-%H%M%S).xcresult"
xcodebuild test \
  -project "$PROJECT" -scheme "$APP_NAME" -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED_DATA" -resultBundlePath "$RESULT" \
  ${SKIP[@]+"${SKIP[@]}"}
echo "$RESULT"
