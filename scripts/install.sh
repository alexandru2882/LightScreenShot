#!/usr/bin/env bash
# Installs the signed app locally (plan §7.3).
# The only existing item it touches is a previous copy of this app at the exact target path
# ($INSTALL_DIR/<APP_NAME>.app, same bundle id). That copy is never deleted: it is moved to the
# backup folder (default: your Trash) under a timestamped name, and the script says so first.
# Usage: ./scripts/install.sh [--no-open] [path/to/App.app]   (default: the archive from ./scripts/build.sh)
# Env:
#   INSTALL_DIR         install folder               (default: /Applications)
#   INSTALL_BACKUP_DIR  where a replaced copy goes   (default: ~/.Trash)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

QUIT_TIMEOUT_S=10
SHOULD_OPEN=1
if [[ "${1:-}" == "--no-open" ]]; then SHOULD_OPEN=0; shift; fi
SRC="${1:-$BUILT_APP}"
TARGET_DIR="${INSTALL_DIR:-/Applications}"   # macOS system location (§7.1 exception), overridable
BACKUP_DIR="${INSTALL_BACKUP_DIR:-$HOME/.Trash}"
DEST="$TARGET_DIR/$APP_NAME.app"
STAMP="$(timestamp)"

bundle_id_of() { plutil -extract CFBundleIdentifier raw -o - "$1/Contents/Info.plist" 2>/dev/null || true; }
is_running() { [[ "$(osascript -e "application id \"$BUNDLE_ID\" is running" 2>/dev/null)" == "true" ]]; }

quit_running_app() {
  is_running || return 0
  echo "Quitting the running $APP_NAME"
  osascript -e "quit app id \"$BUNDLE_ID\"" >/dev/null 2>&1 || true
  for _ in $(seq "$QUIT_TIMEOUT_S"); do is_running || return 0; sleep 1; done
  die "$APP_NAME did not quit within ${QUIT_TIMEOUT_S}s; quit it and re-run."
}

# Refuses anything at the target path that is not a previous copy of this very app.
check_previous_copy() {
  [[ -e "$DEST" || -L "$DEST" ]] || return 0
  [[ -d "$DEST" && ! -L "$DEST" ]] || die "$DEST exists but is not an app bundle; move it away yourself."
  [[ "$(bundle_id_of "$DEST")" == "$BUNDLE_ID" ]] \
    || die "$DEST is not $BUNDLE_ID; move it away yourself, then re-run."
}

move_previous_copy_aside() {
  [[ -e "$DEST" ]] || return 0
  local backup="$BACKUP_DIR/$APP_NAME (replaced $STAMP).app"
  [[ ! -e "$backup" ]] || die "backup path already exists: $backup"
  mkdir -p "$BACKUP_DIR"
  echo "Replacing $DEST (version $(plutil -extract CFBundleShortVersionString raw -o - "$DEST/Contents/Info.plist" 2>/dev/null || echo unknown))"
  echo "  the previous copy is moved, not deleted, to: $backup"
  mv "$DEST" "$backup"
}

require_app "$SRC"
codesign --verify --strict "$SRC" || die "$SRC is not validly signed; run ./scripts/sign.sh first"
[[ "$(bundle_id_of "$SRC")" == "$BUNDLE_ID" ]] || die "$SRC is not $BUNDLE_ID"
[[ -d "$TARGET_DIR" ]] || die "install folder not found: $TARGET_DIR"
check_previous_copy

# Copy next to the target first, so a failed copy leaves any installed version untouched.
STAGED="$TARGET_DIR/$APP_NAME.app.partial-$STAMP"
[[ ! -e "$STAGED" ]] || die "staging path already exists: $STAGED"
ditto "$SRC" "$STAGED" || die "copy failed; the partial copy is left at $STAGED"

quit_running_app
move_previous_copy_aside
mv "$STAGED" "$DEST"
codesign --verify --strict "$DEST"
echo "Installed $DEST"

if [[ "$SHOULD_OPEN" -eq 1 ]]; then
  open "$DEST"   # first run: onboarding (Screen Recording, launch at login)
fi
