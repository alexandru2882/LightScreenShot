#!/usr/bin/env bash
# Runs the Core package unit tests with SwiftPM (works with Command Line Tools only).
# Usage:
#   ./scripts/test-core.sh                 run tests
#   ./scripts/test-core.sh --coverage      run tests, print per-file line coverage, enforce threshold
# Env: CORE_COVERAGE_THRESHOLD (default 0.90), SWIFT_SCRATCH (optional --scratch-path)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORE_DIR="$SCRIPT_DIR/../Packages/Core"
THRESHOLD="${CORE_COVERAGE_THRESHOLD:-0.90}"

ARGS=(--package-path "$CORE_DIR")
if [[ -n "${SWIFT_SCRATCH:-}" ]]; then ARGS+=(--scratch-path "$SWIFT_SCRATCH"); fi

# With Command Line Tools only, coverage builds cannot find the Swift Testing macro plugin.
# Point the compiler at the active toolchain's copy when it exists.
TOOLCHAIN_USR="$(dirname "$(dirname "$(xcrun --find swift)")")"
TESTING_PLUGINS="$TOOLCHAIN_USR/lib/swift/host/plugins/testing"
if [[ -d "$TESTING_PLUGINS" ]]; then
  ARGS+=(-Xswiftc -plugin-path -Xswiftc "$TESTING_PLUGINS")
fi

if [[ "${1:-}" != "--coverage" ]]; then
  swift test "${ARGS[@]}" "$@"
  exit 0
fi
shift

swift test "${ARGS[@]}" --enable-code-coverage "$@"
COV_JSON="$(swift test "${ARGS[@]}" --show-codecov-path)"

python3 -I - "$COV_JSON" "$THRESHOLD" <<'PY'
import json, sys
path, threshold = sys.argv[1], float(sys.argv[2])
data = json.load(open(path))
rows, covered, total = [], 0, 0
for f in data["data"][0]["files"]:
    name = f["filename"]
    if "/Sources/Core/" not in name:
        continue
    lines = f["summary"]["lines"]
    rows.append((name.split("/Sources/Core/")[1], lines["covered"], lines["count"]))
    covered += lines["covered"]
    total += lines["count"]
for name, c, n in sorted(rows):
    pct = 100.0 * c / n if n else 100.0
    print(f"{pct:6.1f}%  {c:5d}/{n:<5d}  {name}")
ratio = covered / total if total else 1.0
print(f"Core line coverage: {ratio:.4f} (threshold {threshold})")
sys.exit(0 if ratio >= threshold else 1)
PY
