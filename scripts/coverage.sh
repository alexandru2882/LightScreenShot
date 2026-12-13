#!/usr/bin/env bash
# Coverage gate (plan §6.4): runs AppTests + CoreTests with coverage and fails below the threshold.
# Gate = line coverage over the app target and Core, minus thin adapters and pure view shells
# (covered by UI and manual tests). Each run writes a new timestamped result bundle under build/;
# old bundles are left in place. Per-file report:
#   xcrun xccov view --report --files-for-target Core <result bundle>
# Usage: ./scripts/coverage.sh
# Env: COVERAGE_THRESHOLD (default 0.80)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
mkdir -p "$ROOT_DIR/build"

RESULT="$ROOT_DIR/build/TestResults-$(timestamp).xcresult"
THRESHOLD="${COVERAGE_THRESHOLD:-0.80}"
EXCLUDED="LiveCaptureProvider.swift LaunchAtLoginAdapter.swift KeyboardShortcutsAdapter.swift \
OverlayView.swift SelectionRenderer.swift TextBoxView.swift ActionToolbarView.swift ToolsToolbarView.swift \
PreferencesView.swift AboutView.swift OnboardingView.swift"

xcodebuild test \
  -project "$PROJECT" -scheme "$APP_NAME" -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED_DATA" -enableCodeCoverage YES -resultBundlePath "$RESULT" \
  -skip-testing:AppUITests

xcrun xccov view --report --json "$RESULT" > "$RESULT.coverage.json"

python3 -I - "$RESULT.coverage.json" "$APP_NAME" "$EXCLUDED" "$THRESHOLD" <<'PY'
import json, sys
path, app_name, excluded, threshold = sys.argv[1], sys.argv[2], set(sys.argv[3].split()), float(sys.argv[4])
gate_targets = {app_name + ".app", "Core"}
data = json.load(open(path))
covered = total = 0
for target in data["targets"]:
    if target["name"] not in gate_targets:
        continue
    files = [f for f in target["files"] if f["name"] not in excluded]
    c = sum(f["coveredLines"] for f in files)
    n = sum(f["executableLines"] for f in files)
    print(f"{target['name']:<24} {c:6d}/{n:<6d} {c / n if n else 1.0:.4f}")
    covered, total = covered + c, total + n
if total == 0:
    sys.exit("error: no gate targets found in the coverage report")
ratio = covered / total
print(f"Line coverage: {ratio:.4f} (threshold {threshold})")
sys.exit(0 if ratio >= threshold else 1)
PY
echo "$RESULT"
