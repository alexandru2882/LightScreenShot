#!/usr/bin/env bash
# Regenerates the app icon PNGs and Contents.json in App/Assets.xcassets/AppIcon.appiconset
# from scripts/generate-icon.swift (original artwork; no SF Symbols, nothing from the original app).
# Existing PNGs with the same names are rewritten in place.
# Usage: ./scripts/generate-icon.sh
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

ICON_SET="$ROOT_DIR/App/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$ROOT_DIR/build"
# Keep the module cache inside build/ so nothing is written next to the sources.
CLANG_MODULE_CACHE_PATH="$ROOT_DIR/build/ModuleCache" swift "$SCRIPT_DIR/generate-icon.swift" "$ICON_SET"
