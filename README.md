# LightScreenShot

A small, fully offline screenshot tool for the macOS menu bar. Press the hotkey (default
**Cmd+Shift+9**), select an area on any screen, annotate it (pencil, line, arrow, ellipse,
rectangle, marker, text), then copy, save, print or share it. No accounts, no uploads, no
telemetry, no network code.

- Apple silicon (arm64), macOS 14 Sonoma or later
- App Sandbox and hardened runtime on; entitlements limited to user-selected files and printing
- Name, bundle id and version live only in `Config/Base.xcconfig`

All commands below run from the project root.

## Install

### From a DMG

Open the DMG and drag the app onto the **Applications** shortcut next to it. Then open it from
Applications. A self-signed or ad-hoc build is not notarized: if macOS blocks a DMG that was
downloaded or copied from another Mac, open System Settings › Privacy & Security and click
**Open Anyway**. A DMG built on the same Mac opens without that step.

### From a local build

```bash
SIGN_MODE=adhoc make build sign install
```

`./scripts/install.sh` copies the signed app to `INSTALL_DIR` (default `/Applications`). If a
previous copy of this app (same bundle id) is at that exact path, the script says so, quits the
running app and moves the old copy to the Trash under a timestamped name; it never deletes it.
Anything else at that path stops the install. Options:

```bash
INSTALL_DIR="$HOME/Applications" ./scripts/install.sh
```

```bash
./scripts/install.sh --no-open
```

### First run

The app has no Dock icon; look for it in the menu bar. On first run an onboarding window asks for
**Screen Recording** permission and offers **Launch at login**. After granting access in System
Settings, use **Quit & Reopen** so the grant takes effect.

### Screen Recording permission and signing

macOS ties the Screen Recording grant to the app's code signature.

- **Ad-hoc builds** (`SIGN_MODE=adhoc`) get a new signature on every build, so macOS asks for
  Screen Recording again after each rebuild and reinstall. If capture stays denied even though the
  app is listed as allowed, reset the stale entry and grant it again:

  ```bash
  ./scripts/reset-tcc.sh
  ```

- **Self-signed builds** (`SIGN_MODE=selfsigned`, the default) keep the grant across rebuilds.
  Create the certificate once in Keychain Access › Certificate Assistant › Create a Certificate,
  with Certificate Type **Code Signing**, then:

  ```bash
  SIGN_MODE=selfsigned SIGN_IDENTITY="LightScreenShot Local Signing" make build sign install
  ```

- **Developer ID** (optional, for distribution) signs, notarizes and staples:

  ```bash
  SIGN_MODE=developer-id SIGN_IDENTITY="Developer ID Application: <Name> (<TEAMID>)" NOTARY_PROFILE=<profile> make dist
  ```

**macOS 15 and later** periodically shows a system prompt asking you to confirm that the app may
keep recording the screen. The app cannot suppress it; choose **Allow** to keep capturing.

## Build

Requirements: Xcode 26 or later (Swift 6.2), command-line tools selected with `xcode-select`.
The only dependency, KeyboardShortcuts, is fetched by Xcode from its pinned version when the
package graph is first resolved.

| Command | What it does |
|---|---|
| `make test` | Core unit tests (SwiftPM), then app and Core tests with `xcodebuild` |
| `make coverage` | Tests with coverage; fails below 80% line coverage (`COVERAGE_THRESHOLD`) |
| `make check` | Offline check: no network code, URLs, network entitlement or ATS key |
| `make build` | Unsigned arm64 Release archive at `build/LightScreenShot.xcarchive` |
| `make sign` | Signs the archived app (`SIGN_MODE`, `SIGN_IDENTITY`) |
| `make dmg` | Drag-to-install DMG under `build/`, named with version and timestamp |
| `make install` | Installs the signed app (see above) |
| `make notarize` | Notarizes the app (Developer ID only; otherwise prints a skip message) |
| `make dist` | check, coverage, build, sign, notarize, DMG, notarize DMG, in order |
| `make reset-tcc` | Resets this app's Screen Recording grant |
| `make icon` | Regenerates the app icon PNGs from `scripts/generate-icon.swift` |

UI tests need Accessibility and automation approval, so they run only on request:

```bash
./scripts/test.sh --ui
```

Every build output goes under `build/` (git-ignored). Result bundles, DMGs and their staging
folders carry a timestamp, and old ones are left in place.

### Configuration

| Variable | Values | Default |
|---|---|---|
| `SIGN_MODE` | `adhoc`, `selfsigned`, `developer-id` | `selfsigned` |
| `SIGN_IDENTITY` | certificate name (self-signed or Developer ID) | none |
| `NOTARY_PROFILE` | keychain profile from `xcrun notarytool store-credentials` | none |
| `INSTALL_DIR` | install folder | `/Applications` |
| `INSTALL_BACKUP_DIR` | where `install.sh` moves a replaced copy | `~/.Trash` |
| `COVERAGE_THRESHOLD` | line-coverage gate | `0.80` |

To rename the app or change its bundle id or version, edit `Config/Base.xcconfig` only; the
scripts and the Makefile read the values from there.

## Project layout

| Path | Contents |
|---|---|
| `App/` | App target: AppKit overlay, SwiftUI Preferences, About and onboarding |
| `Packages/Core/` | Pure Swift package: geometry, annotation model, editor reducer, export |
| `AppTests/`, `AppUITests/` | App-hosted integration tests and XCUITests |
| `Config/` | Build settings and entitlements |
| `scripts/` | Build, test, sign, notarize, package, install, offline check |
| `Tests/MANUAL_SMOKE.md` | Per-release manual checklist |
| `LICENSES/` | Third-party licences |

## Licences

KeyboardShortcuts by Sindre Sorhus, MIT licence: `LICENSES/KeyboardShortcuts-MIT.txt`. The
notice is also shown in the app's About window. The app icon is original artwork drawn by
`scripts/generate-icon.swift`.
