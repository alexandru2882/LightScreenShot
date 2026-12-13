#!/usr/bin/env bash
# Resets only this app's Screen Recording grant (plan §3.10). Run it yourself when a rebuilt
# ad-hoc app is denied capture, or before a clean first-run test. The bundle id comes from
# Config/Base.xcconfig via scripts/config.sh.
# Usage: ./scripts/reset-tcc.sh
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "Resetting the Screen Recording permission for $BUNDLE_ID"
tccutil reset ScreenCapture "$BUNDLE_ID"
echo "Done. Relaunch $APP_NAME; it will ask for Screen Recording again."
