# LightScreenShot — Implementation Plan (local, native macOS screenshot tool)

Source of truth for original behaviour: `REVERSE_ENGINEERING.md` in the project root (static analysis of Lightshot Screenshot 2.22 for macOS). It is cited as "report §n". Report §9 ("Clone design decisions") is **binding**; its rows are cited as "§9 #n".

Conventions:
- `LightScreenShot` and bundle id `com.lex.lightscreenshot` are placeholders, set once in `Config/Base.xcconfig` (see §10).
- All commands run from the project root. No committed file contains an absolute or machine-specific path. Every script resolves its own location through `SCRIPT_DIR`.
- **(new)** marks a deliberate change from the original. **(verify)** marks a design detail that rests on an *(inferred)* claim in the report.

---

## 1. Goals and non-goals

### 1.1 Goals

1. A native macOS menu-bar screenshot tool for **Apple silicon (arm64 only)**, **macOS 14 Sonoma or later**.
2. **Fully local and offline.** The app has no network code and no network entitlement. With App Sandbox on, the OS enforces this.
3. **Feature parity** with every local feature of the original (§2): global hotkey (default Cmd+Shift+9), status menu, frozen-frame overlay on every screen, selection with handles and size badge, overlay keyboard shortcuts, the seven drawing tools, colour, width, text size, undo, and the Copy / Save / Print / Close actions.
4. **Same behaviour, simpler and more robust.** Modern APIs (ScreenCaptureKit, `SMAppService`, ImageIO, `UTType`) and none of the original defects listed in §2.11.
5. Installs by dragging from a DMG or with a build script. Starts at login. Lives in the menu bar. Guides the user through the Screen Recording permission.
6. Personal-use distribution: **self-signed** with a stable local code-signing certificate (§10 #2). Ad-hoc and Developer ID paths stay in the scripts as non-default options.

### 1.2 Non-goals

| Excluded | Why |
|---|---|
| Upload, short links, cloud gallery, accounts / login | No cloud (§9 #8) |
| Analytics, telemetry, crash reporting | §9 #1 |
| Mac App Store build, receipt validation, MAS sandbox requirements | Not distributed through the store (§9 #2) |
| Web search by image, web editor, hand-built social share URLs | All require uploading the image |
| Any of the original's name, icons, artwork or branding | Original assets only: SF Symbols plus a newly designed app icon |
| Intel / universal binary, macOS 13 or earlier | arm64 only; `SCScreenshotManager` needs macOS 14 |
| Moving or deleting committed shapes, extra tools, auto-save to a folder | Not in the original; out of scope for v1 (YAGNI). The only post-commit edit is reopening a text annotation (H16) |

**Scope note on §9 #8.** Report §9 #8 says "save to file and copy to clipboard only". This plan consciously broadens it: **Print** stays because it is a local feature of the original (report §4.7), and an **optional Share…** button (system share sheet, G15) replaces the social buttons. Neither uploads anything from the app.

---

## 2. Feature parity

Legend: **Keep** = same behaviour. **Keep-improved** = same user-facing behaviour, built on modern APIs or with a defect fixed. **Replace-local** = a cloud feature swapped for a local, offline equivalent. **Remove** = dropped. Bug references (NR-n) point to §2.11. In the Notes column, "report §n" is the report and a bare "§n" is this plan. Preference keys are listed in §3.9.

### 2.1 App shell and lifecycle

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| A1 | Agent app, `LSUIElement=true`: no Dock icon or main menu (§2.1) | Same: `LSUIElement=true`, menu-bar only, `.accessory` policy at all times | Keep | |
| A2 | Intel x86_64 only, min macOS 10.7, no hardened runtime (§2.1, §6.3) | arm64 only, min macOS 14, hardened runtime | Keep-improved | |
| A3 | `NSHighResolutionCapable` (§2.1) | Retina-aware throughout | Keep | |
| A4 | No URL scheme (§2.1) | None | Keep | |
| A5 | Launch exceptions caught, logged as "Exception 1/2/3", startup continues (§2.2) | Each startup step (status item, hotkey, permission check) reports failure via `os.Logger` and a visible menu state | Keep-improved | NR-10 |
| A6 | Re-opening the running app (Finder, Launchpad, `open`) starts a capture (§2.2) | Same (`applicationShouldHandleReopen`), except while onboarding is showing | Keep | |
| A7 | Quit removes the status item and terminates at once (§2.2) | Same | Keep | |
| A8 | Opening Preferences switches to Regular policy (Dock icon + main menu) and **disables the hotkey**, re-enabled only via `windowShouldClose:` (§2.2) | Preferences opens with `NSApp.activate()`; the app stays `.accessory`. The hotkey stays registered; the recorder pauses it only while recording a new shortcut | Keep-improved | NR-1 |
| A9 | Notification banners for login/logout (§2.2, §2.3) | No notifications at all; errors use alerts or menu state | Remove | All triggers were cloud features |
| A10 | Per-install `appid` UUID (§2.6, §2.10) | Not created | Remove | Cloud tracking only |
| A11 | No launch at login in the MAS build; `InstallerHelper` is dead code (§2.5) | "Launch at login" via `SMAppService.mainApp`; state read from the service, not stored | Keep-improved (new) | Required by the goal |
| A12 | No move-to-Applications prompt; dead `copyToApplicationsFolder` deletes the existing copy (§2.5, §2.10) | No in-app mover. Install by DMG drag or `./scripts/install.sh`. The app never deletes an installed copy | Keep | |
| A13 | First run: no welcome window; hotkey seeded; colour red registered (§2.10) | First run: onboarding (Screen Recording, launch at login, current hotkey) plus the same seeding | Keep-improved | |
| A14 | Never checks or requests Screen Recording; TCC silently gates `CGDisplayCreateImage` (§3.2) | Preflight at launch and before each capture; onboarding; capture blocked with a clear message until granted | Keep-improved (new) | NR-3 |

### 2.2 Status item and menus

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| B1 | Status item width 24, black image + white template alternate, highlight mode (§2.3) | `NSStatusItem.button.image` = SF Symbol template | Keep-improved | No original artwork |
| B2 | Clicking the item opens the menu (§2.3) | Same | Keep | |
| B3 | "Take screenshot", deferred with `dispatch_async` so the menu closes first; key equivalent = current hotkey (§2.3) | Same, including the deferral and the live hotkey caption | Keep | Menu must not appear in the frozen image |
| B4 | "My gallery (%username%)" (§2.3) | — | Remove | Cloud |
| B5 | "Sign In…" / "Sign Out" and their notifications (§2.3) | — | Remove | Accounts |
| B6 | "Preferences…" (§2.3) | "Preferences…" (Cmd+,) | Keep | |
| B7 | "About Lightshot Screenshot…" (§2.3) | "About LightScreenShot" | Keep | |
| B8 | "Quit Lightshot Screenshot" (§2.3) | "Quit LightScreenShot" (Cmd+Q) | Keep | |
| B9 | Dock menu, reachable only while Preferences is open (§2.3) | — (the app never shows a Dock icon, A8) | Remove | |
| B10 | Main menu (Regular policy only); "Take screenshot" key equivalent never updated; empty Help action (§2.3) | Minimal, never-visible main menu (App, Edit, Window) so Cmd+Q/W/C/V/X/A work in Preferences text fields. No dead items | Keep-improved | NR-8 |
| B11 | Captions update on `NSUserDefaultsDidChangeNotification` (§2.3) | Captions observe the shortcut store | Keep | |
| B12 | `StatusBarIconView` (dead) (§2.3) | — | Remove | |
| B13 | — | "Grant Screen Recording Access…" item, shown only while not granted | Keep-improved (new) | |

### 2.3 Global hotkey and Preferences

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| C1 | Default **Cmd+Shift+9**, seeded when the stored keyCode is 0 or nil (§2.2). So a cleared shortcut, and any shortcut on keyCode 0 (the A key, e.g. Cmd+A), is re-seeded at next launch | Same default, seeded **only when the key was never written** (first run). A cleared shortcut stays cleared; Cmd+A and other A-key shortcuts are kept | Keep-improved **(new)** | Tests `clearedShortcutStaysClearedAfterRelaunch`, `aKeyShortcutIsNotReseeded` |
| C2 | Carbon `RegisterEventHotKey`, exclusive, signature 'MASS' (§2.4) | Carbon via the KeyboardShortcuts package (§3.1 D1); no TCC permission needed | Keep-improved | |
| C3 | Re-registers on every change of the defaults key (§2.4) | Same; old binding unregistered first | Keep | |
| C4 | Ignored while a capture runs (§1.2, §2.2) | Same re-entrancy guard | Keep | |
| C5 | Hotkey while the upload panel is visible shakes it (§4.8) | — | Remove | No upload panel |
| C6 | Validation: F-keys with any modifiers; otherwise Cmd or Ctrl required; Option-only for Space/Esc (§2.4) | Same rules in an own `ShortcutValidator` (Core, unit-tested), applied to every recorder change before it is stored. **Exception:** on macOS 15+ `RegisterEventHotKey` refuses shortcuts whose only modifiers are Option or Option+Shift, so Option-only Space/Esc is accepted on macOS 14 and rejected with an inline message on 15+ | Keep, except macOS 15+ **(new)** | Parity impossible on 15+ |
| C7 | System-shortcut conflict → critical alert; app-menu conflict → beep (§2.4) | Same checks; inline, non-modal error in the recorder. Cmd+Shift+3/4/5 rejected as system shortcuts (report §7) | Keep-improved | Test `systemShortcutConflictShowsInlineError` |
| C8 | Clearing the shortcut leaves no hotkey; caption becomes empty (§2.3), until the next launch re-seeds it (C1) | Clearing leaves no hotkey, caption empty, across relaunches; capture still available from the menu | Keep-improved **(new)** | See C1 |
| C9 | Preferences panel 310×100 with "Capture screenshot:" recorder (§2.4) | Preferences `NSWindow` hosting a SwiftUI view in `NSHostingController` (no SwiftUI `Settings` scene, which an accessory app cannot open reliably from an `NSMenu` on macOS 14), with "Capture shortcut" recorder | Keep | |
| C10 | "Downscale Retina screens", fixed 0.5 factor (§2.4, §3.7) | "Save at 1x (downscale Retina)", factor `1/scale` | Keep-improved | §9 #5, NR-4 |
| C11 | PNG only | "Image format": PNG (default) / JPEG | Keep-improved (new) | §9 #6 |
| C12 | Unused JPEG encoder at quality 1.0 (§4.7) | "JPEG quality" slider 0.1–1.0, default 0.9, enabled only for JPEG | Keep-improved (new) | §9 #6 |
| C13 | — | "Launch at login" toggle (A11) | Keep-improved (new) | |
| C14 | — | "Screen Recording" status row with "Open System Settings" | Keep-improved (new) | |
| C15 | `GlobalShortcut` = archived `MASShortcut` (§2.6) | Library-encoded string; no `NSKeyedUnarchiver` | Keep-improved | |
| C16 | `color` = archived `NSColor`, default red (§2.6) | `annotationColor` as sRGB hex, default red | Keep | |
| C17 | `token`, `appid`, GA plist (§2.6, §5.6) | — | Remove | |
| C18 | — | "Show Share button" toggle (G15) | Keep-improved (new) | |

### 2.4 About

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| D1 | Custom About panel: name, copyright, "Version %@ (build %@)" (§2.9) | SwiftUI About: LightScreenShot, copyright, version and build from the bundle, third-party licences | Keep-improved | report §6.5 |
| D2 | "Terms of Services" opens the privacy page; "Learn more" opens the vendor site (§2.9) | — (one local line: "No data leaves this Mac") | Remove | Network and branding; NR-9 |
| D3 | Template `Credits.rtf` shipped (§2.1) | Not shipped | Remove | NR-16 |

### 2.5 Capture and overlay

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| E1 | Every display grabbed once per session with `CGDisplayCreateImage` (frozen image) (§3.2) | Every display captured once per session with `SCScreenshotManager` at native pixels; overlay shows the frozen image | Keep-improved | report §7, §9 #5 |
| E2 | Own windows can appear in the capture (report §7); the own status-item icon is visible in the captured menu bar | Own windows (Preferences, About, onboarding) excluded via `SCContentFilter(display:excludingWindows:)`; the own **status-item window is kept**, so the menu bar looks as in the original | Keep-improved **(new)** for windows, Keep for the status icon | Pure `CaptureExclusion` in Core; **(verify)** in M1 that the status-item `SCWindow` is identifiable by its window layer |
| E3 | Overlay = `enterFullScreenMode:` per screen, level unset (§3.4) | Borderless panel per screen at `.screenSaver`, joins all Spaces and full-screen apps, no Space switch | Keep-improved | §9 #7, NR-13 |
| E4 | All screens get an overlay; the screen under the mouse becomes key (§3.3) | Same | Keep | |
| E5 | Mouse entering an overlay makes it key unless the colour panel is visible (§3.4) | Same | Keep | |
| E6 | Per-screen view cached by `NSScreenNumber` (§3.3) | Overlays built per session from current screens, released at the end | Keep-improved | Handles display changes between sessions |
| E7 | Frozen image dimmed 50%, selection at full brightness (§3.4) | Same | Keep | |
| E8 | One selection at a time across all screens (§3.3) | Same; a selection never spans screens | Keep | |
| E9 | Ending closes the colour panel and resets all overlays (§3.3) | Same; images and documents released | Keep | |
| E10 | Text field cleared but not hidden on finish (§3.4) | Text editor torn down with the overlay | Keep-improved | NR-11 |
| E11 | Cursors: crosshair on corners, resize on edges, open/closed hand inside (§3.5) | Same (system cursors) | Keep | |
| E12 | Drag on empty area → new selection, clamped to the screen (§3.5) | Same | Keep | |
| E13 | Drag one of 8 handles (~6 pt) → resize (§3.5) | Same; hit area enlarged by 4 pt **(new)** | Keep-improved **(new)** | |
| E14 | Single-click drag inside → move (§3.5) | Same | Keep | |
| E15 | Double-click inside → toggle full-screen selection, second toggle restores (§3.5) | Same | Keep | |
| E16 | Click outside → new selection (§3.5) | Same | Keep | |
| E17 | Rect snapped with `backingAlignedRect` (§3.5) | Snapped to the screen's pixel grid | Keep | |
| E18 | Border white + black dash {3,3}; handles black fill, white stroke (§3.5) | Same look, own drawing | Keep | |
| E19 | Size badge `"%dx%d"` in output pixels, 14 pt, offset 5, kept on screen (§3.5) | Same content and placement; system font; drawn badge (no original image) | Keep | Reflects "Save at 1x" |
| E20 | Toolbars hide on mouseDown, reappear on mouseUp (§4.2) | Same | Keep | |
| E21 | Mouse-moved tracking always active (§3.1) | Same | Keep | |
| E22 | — | Screen configuration change during a session cancels it | Keep-improved (new) | Frozen frames would be stale |

### 2.6 Overlay keyboard

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| F1 | Cmd+S → Save (§4.6) | Same | Keep | |
| F2 | Cmd+D → Upload (§4.6) | Unbound (beep) | Remove | |
| F3 | Cmd+X → Close (§4.6) | Same | Keep | |
| F4 | Cmd+C → Copy (§4.6) | Same | Keep | |
| F5 | Cmd+E → web edit (§4.6) | Unbound (beep) | Remove | |
| F6 | Cmd+P → Print (§4.6) | Same | Keep | |
| F7 | Cmd+A / Cmd+F → toggle full-screen selection (§4.6) | Same | Keep | |
| F8 | Cmd+Z → undo; empty stack resets the tool by direct ivar write (§4.6) | Same behaviour; tool changes only through one setter | Keep-improved | NR-7 |
| F9 | No redo (§3.8) | Cmd+Shift+Z → redo | Keep-improved (new) | report §7 |
| F10 | Esc: tool active → deselect tool (text committed); else cancel (§4.6, §3.8) | Same two-stage Esc; text tool Esc **commits** | Keep | §9 #4 |
| F11 | Cmd+keypad + / − → width ±1 (§4.6) | Same, plus Cmd+= / Cmd+- | Keep-improved | Keyboards without keypad |
| F12 | Arrows move 1 pt, 2 pt on auto-repeat; reset the tool (§3.6) | Same | Keep | |
| F13 | Shift+arrows resize from right/bottom edge, 1 pt or 2 pt on auto-repeat, clamped (§3.6) | Same | Keep | |
| F14 | Scroll wheel → width, or font size over the text field, driven by `scrollingDeltaY` (§3.8, §4.6) | Same targets; step **(verify)**: the original likely applies the delta proportionally. v1 uses `round(scrollingDeltaY)` clamped to ±1 per event until checked against the original | Keep **(verify)** | |
| F15 | Letter shortcuts matched by physical ANSI key code (§4.6) | Same: letters, Esc, arrows and keypad all matched by physical `keyCode` (ANSI positions), regardless of keyboard layout | Keep | Decided §10 #4 |
| F16 | Drawing tools have no shortcuts (§4.4) | Same | Keep | |
| F17 | Actions before a selection exists: not traced | Cmd+S/C/P beep until a non-empty selection exists | Keep-improved | |

### 2.7 Toolbars

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| G1 | Three custom-drawn bars (main, draw, share) with hover/down states (§4.1) | Two bars (action, tools) of real `NSButton`s with SF Symbols, tooltips and accessibility identifiers | Keep-improved | No original artwork |
| G2 | Fires on release over **any** button (§4.1) | Fires only if press and release are on the same button | Keep-improved | NR-5 |
| G3 | Main bar candidates 0–5, offset 5 (§4.2) | Same order and offset, no share-bar slot | Keep | Pure function |
| G4 | Draw bar: right, left, inside right, clamped (§4.2) | Same order; never intersects the action bar | Keep | |
| G5 | Near-full-screen selection → bars inside, main forced to `{x+40, y}` (§4.2) | Same fallback | Keep | |
| G6 | Share bar placement and inverted bubble (§4.2, §4.5) | — | Remove | Replaced by G15 |
| G7 | Main: Upload (§4.3) | — | Remove | |
| G8 | Main: Share toggles the share bar (§4.3) | Optional "Share…" (G15) | Replace-local | |
| G9 | Main: Search by image (§4.3) | — | Remove | |
| G10 | Main: Print (§4.3) | Same | Keep | |
| G11 | Main: Copy (§4.3) | Same | Keep | |
| G12 | Main: Save (§4.3) | Same | Keep | |
| G13 | Main: Close (§4.3) | Same (discards the capture) | Keep | |
| G14 | Tool change un-highlights Share but leaves the bar (§4.3) | — | Remove | NR-6 |
| G15 | Share bar: Facebook, Twitter, VK, Pinterest (§4.5) | One **optional** "Share…" button → `NSSharingServicePicker` with a local file, **hidden by default** (enable in Preferences) | Replace-local | Pref + build flag; §10 #3 |
| G16 | Draw bar order: pencil, line, arrow, ellipse, rectangle, marker, text, colour, undo (§4.4) | Same order, plus a text-size control | Keep | |
| G17 | Clicking the active tool deselects it (§4.4) | Same | Keep | |
| G18 | 16×16 colour swatch; `NSColorPanel` above the overlay, crayon mode, broadcast and persisted (§4.4) | Same | Keep | |
| G19 | Font size only by scroll wheel (§3.8) | Scroll wheel + toolbar size control, default 24 | Keep-improved | §9 #16 |
| G20 | Undo button (§4.4) | Same, disabled when nothing to undo | Keep-improved | |
| G21 | Hidden Edit action, dead `buttonClicked:` (§4.3) | — | Remove | |

### 2.8 Drawing tools

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| H1 | Destructive rasterisation, full-image snapshot undo (§3.8) | Vector annotation model over the base image, flattened at export; same output | Keep-improved | report §7 |
| H2 | Pencil: freehand path, round joins/caps (§3.8) | Same | Keep | |
| H3 | Line: stroke + end dots radius 0.45·w (§3.8) | Same | Keep | |
| H4 | Arrow: head 4·w+15, wings ±π/16, shaft ends 3·w+15 back when long enough (§3.8) | Same geometry | Keep | |
| H5 | Ellipse, normalised rect, stroked (§3.8) | Same | Keep | |
| H6 | Rectangle, stroked (§3.8) | Same | Keep | |
| H7 | Marker: RGB at alpha 0.3 (§3.8) | Same | Keep | |
| H8 | Text: Verdana 24, borderless, transparent (§3.8) | System font 24 default, current colour | Keep-improved | §9 #16 |
| H9 | Font 10–250 via scroll (§3.8) | Same range; scroll + toolbar | Keep | |
| H10 | Draggable text box, auto-resize, min width 60, Return/Tab literal (§3.8) | Same | Keep | |
| H11 | Text commits on next text click, tool change, Esc (§3.8, §8 #4) | Same, plus any export action and session end; empty text discarded | Keep | |
| H12 | Live preview; cursor hidden while drawing; brush circle = width (§3.8) | Same | Keep | |
| H13 | Width default 3, clamp 3–50, shared across screens, not persisted (§3.8, §3.3) | Same | Keep | |
| H14 | Drawing outside the selection is cropped away (§3.8) | Same (clipped at export) | Keep | |
| H15 | Unbounded undo, no redo, cleared per session (§3.8) | Undo + redo, depth cap 100, cleared per session | Keep-improved | NR-12 |
| H16 | — | With the text tool, clicking an existing text annotation reopens it for editing | Keep-improved (new) | Replaces, does not duplicate |

### 2.9 Actions and export

| # | Original behaviour (report §) | New app behaviour | Status | Notes |
|---|---|---|---|---|
| I1 | Crop native at scale>1; fixed 0.5 when downscaling (§3.7) | Native by default; "Save at 1x" → `1/scale` | Keep-improved | §9 #5 |
| I2 | Copy: PNG only (§4.7) | PNG + TIFF on the pasteboard; ignores the format preference | Keep-improved | report §7 |
| I3 | Save: `NSSavePanel`, "Screenshot at MMM dd HH-mm-ss.png", can create folders, PNG only (§4.7) | Same panel and name; extension and encoder follow the format preference; `UTType`; panel remembers the last folder | Keep-improved | §9 #6 |
| I4 | Save write result not surfaced (§4.7) | Errors shown in an alert | Keep-improved | NR-2 |
| I5 | Print: shared print info, fit, centred, print panel (§4.7) | Same | Keep | Needs `print` entitlement |
| I6 | GA hit before every action (§4.7) | — | Remove | §9 #1 |
| I7 | Online actions write a temp PNG (§2.8, §4.7) | Temp file only for Share, in the app's temporary directory, left to the OS to purge | Keep-improved | |
| I8 | Overlay hides before the action (§4.3) | Same | Keep | |
| I9 | JPEG at quality 1.0, unused (§4.7) | JPEG at the configured quality | Keep-improved | |

### 2.10 Removed / replaced (cloud and telemetry)

| Original feature (report §) | New app | Reason |
|---|---|---|
| Upload to prntscr.com, short link, "Uploading" PanelBar with Open/Copy URL, Cmd+D (§4.3, §4.8, §5.3) | **Removed**; Cmd+D unbound | No cloud (§9 #8). The original also sent images over plain HTTP with a static salt (§6.7) |
| Edit in the web editor, Cmd+E (§4.3, §4.7) | **Removed**; Cmd+E unbound | Requires upload |
| Search similar images (Google; TinEye unreachable) (§4.3, §4.7) | **Removed** | Requires uploading the image to a third party |
| Share to Facebook / Twitter / VK / Pinterest (§4.5, §4.7) | **Replaced, optional**: one "Share…" button → `NSSharingServicePicker` with the flattened image as a local file | OS-mediated (AirDrop, Mail, Messages, Notes…). The app makes no network call; any upload happens only in a service the user picks, outside the app |
| E-mail link (unreachable) (§4.7) | **Removed**; Mail is reachable through the share sheet | Local file instead of a link |
| Sign In / Sign Out, LoginPanel, browser login polling (§2.3, §2.7, §5.5) | **Removed** | No accounts |
| My gallery (§2.3, §5.1) | **Removed** | Cloud gallery |
| `appid`, `token`, computer-name disclosure (§2.6, §5.5) | **Removed** | Tracking and privacy |
| Google Analytics urchin hits, `ga_uid`, GA plist (§5.6) | **Removed** | §9 #1 |
| Imgur uploaders (dead) (§5.4) | **Removed** | Dead and cloud |
| About links to the vendor site (§2.9) | **Removed** | Network and branding |
| `network.client` entitlement, ATS exceptions (§5.2, §6.2) | **Removed**: no network entitlement, no network code, no ATS key | Fully offline. If network is ever added: HTTPS with TLS 1.2+ only, no ATS exceptions (§9 #3) |
| Dead code: `StatusBarIconView`, `InstallerHelper`, `buttonClicked:` (§2.3, §2.5, §4.3) | **Removed** | report §7 Housekeeping |

### 2.11 Original bugs that must NOT be reproduced

| ID | Original defect (report §) | Prevention in the new app | Verified by |
|---|---|---|---|
| NR-1 | Hotkey lost after Preferences: re-enabled only via `windowShouldClose:` (§2.2, §7) | Hotkey never unregistered for Preferences; recorder pauses it only while recording | Integration test: close Preferences by button, Cmd+W and app deactivation, then the hotkey still fires |
| NR-2 | Silent failures: empty `didFailWithError:`, stuck upload panel blocking captures (§5.3, §8 #8) | Every fallible operation returns a typed `AppError` shown as an alert or menu state; nothing caught and ignored | Failure-injection integration tests |
| NR-3 | No permission handling: capture silently returns wallpaper or blank (§3.2) | Preflight before every capture, onboarding, blocked state | `PermissionFlowTests` |
| NR-4 | Fixed 0.5 downscale, wrong on non-2× displays (§3.7) | `1/scale` from the actual capture | Export tests at 1×, 2×, 3× |
| NR-5 | Toolbar fires on release over any button (§4.1) | Standard `NSButton` tracking | UI test |
| NR-6 | Share highlight and visibility out of sync (§4.3) | No share bar; toolbar state derived from `EditorState` | `ToolbarStateTests.toolbarStateIsDerivedFromEditorState` |
| NR-7 | Tool reset by direct ivar write on undo, cursor/toolbar out of sync (§4.6) | One reducer path updates tool, cursor and toolbar | Reducer test |
| NR-8 | Stale main-menu key equivalent (§2.3) | Every capture menu item binds to the shortcut store | `MenuTests` |
| NR-9 | Mislabelled link: "Terms of Services" opens privacy (§2.9) | Links removed; rule: labels match actions | `AboutUITests.aboutHasNoLinks` + `check-offline.sh` (no `http(s)://` strings) |
| NR-10 | Launch exceptions logged and ignored (§2.2) | See NR-2 | |
| NR-11 | Text field left alive after finish (§3.4) | Editor torn down with the overlay | `OverlaySessionTests.sessionEndTearsDownTextEditor` (M4.6) |
| NR-12 | Unbounded full-image undo snapshots (§3.8) | Vector undo with depth cap | `HistoryTests` |
| NR-13 | Overlay via `enterFullScreenMode:`: Spaces / Stage Manager problems (§3.4, §7) | Screen-saver-level panels (§9 #7) | `OverlayWindowTests` + manual smoke |
| NR-14 | Cleartext HTTP, TLS 1.0/1.1, plaintext token, main-thread semaphores (§5.2, §5.5, §6.7) | No network code at all | `scripts/check-offline.sh` |
| NR-15 | Malformed Twitter template / double `%@` (§4.7) | No hand-built share URLs; system share sheet only | `check-offline.sh` (no URL strings or URL templates in sources) |
| NR-16 | Missing licence notices, stray header, template `Credits.rtf` (§2.1, §6.5) | Licences in About; bundle content checked by `check-offline.sh` | Build step |

---

## 3. Architecture

### 3.1 Key decisions (resolved)

| # | Decision | Chosen option | Rationale |
|---|---|---|---|
| D1 | Global hotkey | **KeyboardShortcuts** (Sindre Sorhus, MIT), pinned exact version, used only behind `HotkeyService` and in `PreferencesView` | Replaces the MASShortcut classes (report §1.1 #24–28, §2.4): recorder, layout-aware key names, system-conflict check, defaults binding. The library has no public validator matching MASShortcut's rules, so validation is an own `ShortcutValidator` in Core (C6). Uses Carbon `RegisterEventHotKey` (no Accessibility or Input Monitoring permission), supports Swift 6, pauses the hotkey while recording (fixes NR-1). An own wrapper would be ~400 hard-to-test lines of Carbon and `UCKeyTranslate` code. Swappable because it is confined to two files |
| D2 | App Sandbox | **On**, with a no-sandbox entitlements file for debugging only | Without the sandbox, the missing `network.client` entitlement does not stop network access; with it, the OS enforces "offline". Everything needed works sandboxed: ScreenCaptureKit + TCC, Carbon hotkeys, `SMAppService.mainApp`, `NSSavePanel`, printing, share picker, pasteboard. Hardened runtime is on either way |
| D3 | Activation policy | Always `.accessory`; SwiftUI windows open with `NSApp.activate()` | Simpler than the original's Regular/Accessory flip (report §2.2) and removes NR-1's cause. No Dock icon, so no Dock menu |
| D4 | Overlay focus | Non-activating `NSPanel` that can become key; the app activates only for modals (save, print, share) | Keyboard input without stealing focus; focus returns to the user's app on close. Fallback if keys are not delivered on a macOS version: `NSApp.activate()` before showing (verified in M1) |
| D5 | Annotation model | Immutable vector document + `History` (cap 100, with redo) | report §7; NR-12 |
| D6 | Session ownership | One `CaptureCoordinator` owns one `EditorState` per session; overlays are rebuilt per session | Single source of truth; handles display changes |
| D7 | Colour picker | Swatch → shared `NSColorPanel` raised above the overlay level (parity with report §4.4) | No custom palette in v1 (YAGNI) |
| D8 | Share temp file | Written to the app's temporary directory; the app does not remove it, the OS purges it | Simple and safe while the receiving service reads the file |
| D9 | Notifications | None | No original trigger survives |
| D10 | Project generation | Committed `.xcodeproj` + one local Swift package for pure logic | No generator dependency; logic testable with `swift test` |

### 3.2 Tech stack

| Concern | Choice | Why |
|---|---|---|
| Language | Swift 6.2, Swift 6 language mode, strict concurrency `complete` | Compile-time data-race safety. App target uses default `MainActor` isolation; the Core package stays `nonisolated` |
| Toolchain | Xcode 26 | Ships Swift 6.2 features used here (`@concurrent`, default isolation) |
| Overlay, canvas, toolbars, menu bar | AppKit (`NSPanel`, `NSView`, `NSStatusItem`, `NSButton`) | Pixel-exact drawing, cursor control, event control, window levels |
| Preferences, About, Onboarding | SwiftUI views hosted in `NSHostingController` inside plain `NSWindow`s opened by `WindowPresenter`; no SwiftUI `Settings` scene | Simple forms, little code; opening a `Settings` scene from an `NSMenu` in an accessory app is unsupported on macOS 14 |
| Capture | ScreenCaptureKit `SCScreenshotManager.captureImage(contentFilter:configuration:)` | `CGDisplayCreateImage` (report §3.2) is obsoleted in macOS 15 (report §7); SCK excludes own windows and the cursor |
| Minimum OS | macOS 14 Sonoma | Required by `SCScreenshotManager`; also gives `SMAppService`, `NSApp.activate()`, Observation |
| Architecture | arm64 only (`ARCHS = arm64`, `ONLY_ACTIVE_ARCH = NO` for Release) | Goal; the original is x86_64-only (report §6.3) |
| Launch at login | `SMAppService.mainApp` | Replaces dead `LSSharedFileList` code (report §2.5); no helper, no entitlement |
| Preferences storage | `UserDefaults` through a typed `PreferencesStore` | Same mechanism as the original (report §2.6), no archived blobs |
| Image encoding | ImageIO `CGImageDestination` + `UTType` | PNG/JPEG with quality; replaces the `NSImage` categories (report §4.7) |
| Logging | `os.Logger` (subsystem = bundle id), local only | §9 #1 |
| Tests | Swift Testing for unit and integration (integration bundle hosted by the app); XCTest only for XCUITest and `measure` performance tests | XCUITest and `measure` require XCTest |
| Third-party dependencies | KeyboardShortcuts only | No network code; MIT notice ships in About and `LICENSES/` |

### 3.3 Project layout

```
<project root>
├── LightScreenShot.xcodeproj
├── Config/
│   ├── Base.xcconfig                      APP_NAME, BUNDLE_ID, version: the one place to rename
│   ├── LightScreenShot.entitlements             sandbox, user-selected read-write, print
│   └── LightScreenShot-nosandbox.entitlements   debugging only
├── App/                                   app target (AppKit + SwiftUI, default MainActor)
│   ├── AppMain.swift, AppDelegate.swift   bootstrap, reopen → capture, wiring
│   ├── Info.plist
│   ├── Assets.xcassets                    new app icon only; SF Symbols elsewhere
│   ├── Shell/       StatusItemController, HotkeyService, LaunchAtLoginService, PermissionService
│   ├── Capture/     CaptureCoordinator, LiveCaptureProvider, FakeCaptureProvider (#if DEBUG)
│   ├── Overlay/     OverlayPanel, OverlayView, OverlayInputHandler, SelectionRenderer,
│   │                TextBoxView, ToolbarController, ActionToolbarView, ToolsToolbarView,
│   │                ColorPanelBridge, CursorController
│   ├── Export/      ClipboardExporter, FileExporter, PrintExporter, ShareExporter
│   ├── UI/          PreferencesView, AboutView, OnboardingView, WindowPresenter
│   └── Support/     AppError, AlertPresenter
├── Packages/Core/                         local SwiftPM package: no AppKit, nonisolated, pure
│   ├── Package.swift
│   ├── Sources/Core/
│   │   ├── Geometry/    CoordinateSpace, Selection (+ SelectionReducer), ToolbarLayout, SizeBadge
│   │   ├── Annotation/  Annotation, AnnotationDocument, ArrowGeometry, AnnotationRenderer,
│   │   │                AnnotationHitTester, History
│   │   ├── Editor/      EditorState, EditorAction, EditorReducer
│   │   ├── Input/       KeyCommandMap, ShortcutValidator, TextEditingKeyRouter
│   │   ├── Capture/     ScreenCaptureProviding, CapturedDisplay, CaptureError, CaptureExclusion
│   │   ├── Export/      ImageFlattener, OutputScale, ImageEncoder, ImageFormat, FileNamer
│   │   ├── Preferences/ PreferenceKeys, PreferencesStore
│   │   └── Ports/       ScreenPermissionChecking, LaunchAtLoginControlling, PasteboardWriting,
│   │                    Relaunching, Clock (protocols; real adapters live in App, fakes in tests)
│   └── Tests/CoreTests/                   unit tests (+ Golden/ PNGs)
├── AppTests/                              integration tests (app-hosted)
├── AppUITests/                            XCUITest overlay flows
├── Tests/MANUAL_SMOKE.md                  per-release manual checklist
├── scripts/                               config (sourced), test, build, sign, notarize, package-dmg, install,
│                                          reset-tcc, coverage, check-offline
├── LICENSES/KeyboardShortcuts-MIT.txt
├── Makefile                               thin wrapper around scripts/
└── README.md                              install and build, commands relative to the project root
```

Test hooks (`FakeCaptureProvider` and the `-UITest…` launch arguments, §6.3) are compiled only under `#if DEBUG`.

### 3.4 Component diagram

```
 ┌──────────────────────── App process (sandboxed, no network) ─────────────────────────┐
 │  HotkeyService ──┐   StatusItemController ──┐   AppDelegate (reopen, report §2.2) ──┐ │
 │                  └────────────────┬─────────┴────────────────────────────────────────┘ │
 │                                   ▼                                                     │
 │                     CaptureCoordinator (@MainActor, Phase state machine)                │
 │        PermissionService ◄──┤      │ [CapturedDisplay]       │ export(request)          │
 │                             ▼      ▼                          ▼                          │
 │        ScreenCaptureProviding   OverlayPanel ×N           Exporters                     │
 │        ├ LiveCaptureProvider     └ OverlayView            ├ ClipboardExporter           │
 │        └ FakeCaptureProvider       ├ SelectionRenderer    ├ FileExporter (NSSavePanel)  │
 │          (DEBUG)                   ├ TextBoxView          ├ PrintExporter               │
 │                                    └ ToolbarController    └ ShareExporter (optional)    │
 │                     EditorAction ▼          ▲ EditorState                               │
 │   ┌──────────────────── Core (pure Swift package) ──────────────────────────────┐      │
 │   │ EditorReducer · Selection · ToolbarLayout · KeyCommandMap · History ·        │      │
 │   │ AnnotationDocument · AnnotationRenderer · ArrowGeometry · ImageFlattener ·   │      │
 │   │ ImageEncoder · OutputScale · FileNamer · PreferencesStore · CoordinateSpace  │      │
 │   └──────────────────────────────────────────────────────────────────────────────┘      │
 │  PreferencesView / AboutView / OnboardingView (SwiftUI) ── PreferencesStore, LaunchAtLogin│
 └─────────────────────────────────────────────────────────────────────────────────────────┘
          │ UserDefaults (container)       │ TCC (Screen Recording)        │ SMAppService
```

### 3.5 Data flow: hotkey → capture → overlay → annotate → action

```
1 Trigger     Hotkey / menu "Take screenshot" (deferred one run-loop turn) / app reopen (report §2.2, §2.3)
              → CaptureCoordinator.start()      ignored unless phase == .idle (report §1.2)
2 Permission  PermissionService.isGranted (CGPreflightScreenCaptureAccess)
              no → onboarding window, phase stays .idle, stop
3 Capture     phase = .capturing (set before the first await)
              await provider.captureAll(screens)   all displays in parallel, app excluded, no cursor,
              native pixel size, timeout 5 s → [CapturedDisplay]
4 Overlay     one OverlayPanel per NSScreen (matched by displayID == NSScreenNumber), .screenSaver level,
              all Spaces + full-screen auxiliary (§9 #7); panel under the mouse becomes key (report §3.3)
              phase = .editing(EditorState.initial(prefs))
5 Select      events → OverlayInputHandler → EditorAction → EditorReducer → new EditorState
              one selection across all screens; toolbars hidden while the mouse is down,
              placed by ToolbarLayout on mouse-up (report §3.5, §3.6, §4.2)
6 Annotate    commits append Annotation values; History records each commit; Cmd+Z / Cmd+Shift+Z
7 Action      Cmd+C / Cmd+S / Cmd+P / Share
              open text committed first (report §3.8, §9 #4) → ImageFlattener → CGImage
              overlays closed → phase = .exporting → exporter runs → phase = .idle
8 Cancel      Close button / Cmd+X / an Esc that reaches the cancel stage (no open text, no tool active;
              F10, §4.8) → no flattening; overlays closed → phase = .idle
```

The overlay and `ImageFlattener` draw annotations through the same `AnnotationRenderer`, so screen and file output cannot drift apart.

### 3.6 Original class → new type mapping (all 46, report §1.1)

| # | Original | New type(s) | Notes |
|---|---|---|---|
| 1 | `AppDelegate` | `AppDelegate`, `StatusItemController`, `CaptureCoordinator`, `HotkeyService` | Split by responsibility; login glue dropped |
| 2 | `LoginPanel` | dropped | Cloud login |
| 3 | `Common` | dropped | UUID/MD5/temp names were upload-only; no notifications |
| 4 | `ScreenshotView` | `OverlayPanel`, `OverlayView`, `OverlayInputHandler`, `EditorState`/`EditorReducer` | No `enterFullScreenMode:` |
| 5 | `ScreenshotSelection` | `Selection` + `SelectionReducer` (Core), `SelectionRenderer` | |
| 6 | `TextField` | `TextBoxView` + `Annotation.text` | 24 pt default, 10–250 |
| 7 | `ToolbarsController` | `ToolbarLayout` (Core) + `ToolbarController` | No share-bar candidates |
| 8 | `ScreenshotToolbar` | `ActionToolbarView` / `ToolsToolbarView` with `NSButton`s | No hand hit-testing |
| 9 | `MainToolbar` | `ActionToolbarView` + `KeyCommandMap` | Upload/Search/Edit removed |
| 10 | `DrawToolbar` | `ToolsToolbarView` + `ColorPanelBridge` | |
| 11 | `ShareToolbar` | optional Share button → `ShareExporter` | |
| 12 | `ScreenshotActions` | `ClipboardExporter`, `FileExporter`, `PrintExporter`, `ShareExporter` | No GA hit |
| 13 | `PanelBar` | dropped | Upload panel |
| 14 | `AboutPanel` | `AboutView` | No external URLs; acknowledgements |
| 15 | `StatusBarIconView` (dead) | dropped | |
| 16 | `InstallerHelper` (dead) | login item → `LaunchAtLoginService`; mover dropped | |
| 17–22 | `prntscrcom`, `ImageUploader`, `PrntscrUploader`, `ImgurUploader`, `ImgurUploaderv3`, `PrntscrApi10Async` | dropped | Cloud / dead |
| 23 | `GoogleAnalytics` | dropped | §9 #1 |
| 24–27 | `MASShortcut`, `MASShortcutHotKey`, `MASShortcutUserDefaultsHotKey`, `MASShortcutDefaultsObserver` | KeyboardShortcuts behind `HotkeyService` | |
| 28 | `MASShortcutView` | `KeyboardShortcuts.Recorder` in `PreferencesView` | |
| 29–39 | JSONModel family, `NSArray(JSONModel)`, `NSManagedObject(JSONModel)` | dropped | Account API only; no Core Data |
| 40 | `NSBitmapImageRep(cropToRect)` (unused) | dropped | `CGImage.cropping(to:)` |
| 41–42 | `NSImage(saveAsJpgWithName)`, `NSImage(saveAsPngWithName)` | `ImageEncoder` | JPEG quality from prefs, not fixed 1.0 |
| 43 | `NSImage(cropToRect)` | `ImageFlattener` + `OutputScale` | `1/scale`, not 0.5 |
| 44 | `NSImage(createThumb)` | dropped | Upload thumbnails only |
| 45–46 | `NSAttributedString(Geometrics)`, `NSString(Geometrics)` | dropped | `NSTextView` sizing |

### 3.7 Concurrency model (Swift 6 strict)

- **App target**: default `MainActor` isolation. All AppKit/SwiftUI types, `CaptureCoordinator`, services and exporters are main-actor. No locks.
- **Core**: `nonisolated`, `Sendable` value types and pure functions. The reducer is synchronous and runs on the main actor.
- **Capture**: `protocol ScreenCaptureProviding: Sendable`. `LiveCaptureProvider` is a stateless `Sendable` struct that runs one `SCScreenshotManager.captureImage` per display inside `withThrowingTaskGroup`, raced against a timeout task (`CAPTURE_TIMEOUT = 5 s`). `CGImage` is `Sendable` in current SDKs; if the SDK in use does not mark it so, wrap it in a single `@unchecked Sendable` `ImageBox` with a comment. No other unchecked conformance is allowed.
- **Export**: `ImageFlattener.flatten` and `ImageEncoder.encode` are `@concurrent nonisolated` async functions, so large encodes run off the main actor.
- **Re-entrancy**: the coordinator sets `.capturing` synchronously before its first `await`, so a second trigger is ignored. Every resumption re-checks the phase; a session cancelled during capture discards its result.
- **Callbacks** (hotkey, save/print completion) arrive on main; `withCheckedContinuation` only where it makes linear flow clearer.

### 3.8 State management

- **Single source of truth per session**: `EditorState` (Core, immutable struct), owned by `CaptureCoordinator`. `EditorReducer.reduce(state, action) -> EditorState` returns a new value; the coordinator assigns it and tells the affected views and `ToolbarController` to update.
- `EditorState` fields: `captures: [DisplayID: CapturedDisplay]`, `selection: SelectionState?` (with its `displayID`; one across all screens, report §3.3), `tool: Tool?` (nil = selection mode, the original's −1), `color`, `lineWidth` (3…50, default 3), `fontSize` (10…250, default 24), `history: History<AnnotationDocument>`, `draft: Annotation?`, `textDraft: TextDraft?`.
- **Annotations** carry the `displayID` of the screen they were drawn on. One history per session (one Cmd+Z stack), cleared at session start (report §3.4). Export uses only the annotations of the selection's display.
- **Session phases** (`CaptureCoordinator.Phase`): `.idle → .capturing → .editing(EditorState) → .exporting → .idle`. Cancel (Close, Cmd+X, or an Esc that reaches the cancel stage of the two-stage Esc, F10) returns to `.idle` from `.capturing` or `.editing`; inside `.editing` an Esc first commits open text and deselects the tool, and only a further Esc cancels. Screen-parameter changes and capture errors also return to `.idle`.
- **Invariant**: every exit path (success, cancel, error) leaves `.idle`, all overlays closed, the colour panel closed and its level restored, the cursor visible.
- **Persistent state**: only §3.9. Line width and font size last for the app run and are not saved (as in the original, report §3.3); colour persists (report §2.6).

### 3.9 Preferences schema (`UserDefaults.standard`)

| Key | Type | Default | Values | Notes |
|---|---|---|---|---|
| `KeyboardShortcuts_captureScreenshot` | library-encoded string | Cmd+Shift+9 | any valid shortcut, or none | `KeyboardShortcuts.Name("captureScreenshot", default: .init(.nine, modifiers: [.command, .shift]))`; report §2.2 |
| `imageFormat` | String | `"png"` | `"png"`, `"jpeg"` | §9 #6. Save and Share; Copy is always PNG + TIFF |
| `jpegQuality` | Double | `0.9` | 0.1…1.0 | JPEG only |
| `saveAt1x` | Bool | `false` | | §9 #5; also changes the size badge |
| `annotationColor` | String `#RRGGBBAA` (sRGB) | `"#FF0000FF"` | | Replaces archived `NSColor` (report §2.6) |
| `showShareButton` | Bool | `false` | | Optional share replacement |
| `hasCompletedOnboarding` | Bool | `false` | | |
| `prefsSchemaVersion` | Int | `1` | | Future migrations |

Launch at login is **not** stored; `SMAppService.mainApp.status` is read live. Defaults are registered with `register(defaults:)`; `PreferencesStore` clamps invalid stored values on read. Constants that are not preferences live in Core: `DEFAULT_LINE_WIDTH = 3`, `LINE_WIDTH_RANGE = 3...50`, `DEFAULT_FONT_SIZE = 24`, `FONT_SIZE_RANGE = 10...250`, `MARKER_ALPHA = 0.3`, `OVERLAY_DIM = 0.5`, `TOOLBAR_OFFSET = 5`, `MAX_UNDO_DEPTH = 100`, `CAPTURE_TIMEOUT = 5`.

### 3.10 Permissions, entitlements, Info.plist

**Screen Recording (TCC)**
- At launch and before each capture: `CGPreflightScreenCaptureAccess()` (never prompts).
- If missing: `OnboardingView` explains the need and offers **Grant Access**, which calls `CGRequestScreenCaptureAccess()` (system prompt, first time only) and opens `x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture`. A **Quit & Reopen** button follows, because the grant often takes effect only after relaunch.
- The engine never requests access while a session runs. An SCK "user declined" error routes to onboarding.
- macOS 15+ shows periodic system re-confirmation prompts for screen capture; the app cannot suppress them. Onboarding and README mention this.
- The grant is tied to the code signature's designated requirement. **Ad-hoc signing changes it on every build and resets the grant**; see §7.4. Reset explicitly with:

```bash
./scripts/reset-tcc.sh
```

(`reset-tcc.sh` runs `tccutil reset ScreenCapture "$BUNDLE_ID"` with the bundle id read from `Config/Base.xcconfig`.)

**Quit & Reopen** (sandbox-safe): `NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration:)` with `createsNewApplicationInstance = true`; in its completion handler, on success `NSApp.terminate(nil)`, on error an alert asking the user to reopen manually. Behind a `Relaunching` port so it is unit-tested with a fake.

**Network**: no network entitlement, no network code, no `NSAppTransportSecurity` key. With the sandbox on, outbound connections are blocked by the OS. If network is ever added: HTTPS with TLS 1.2+ only (§9 #3).

**`Config/LightScreenShot.entitlements`**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <true/>
    <key>com.apple.security.files.user-selected.read-write</key>
    <true/>
    <key>com.apple.security.print</key>
    <true/>
</dict>
</plist>
```

Hardened runtime on (`ENABLE_HARDENED_RUNTIME = YES`) with no runtime-exception entitlements. Compared with the original (report §6.2), `network.client` is gone.

**Info.plist**: `CFBundleIdentifier = $(BUNDLE_ID)` (`com.lex.lightscreenshot`), `CFBundleName = $(APP_NAME)`, `LSUIElement = YES`, `LSMinimumSystemVersion = 14.0`, `LSApplicationCategoryType = public.app-category.productivity`, `NSHighResolutionCapable = YES`, `NSHumanReadableCopyright`. No URL types, no ATS dictionary.

### 3.11 Error handling

- `enum AppError: Error { permissionDenied, noDisplays, displayNotFound, captureFailed(underlying), captureTimedOut, emptySelection, encodeFailed, writeFailed(url, underlying), printFailed, launchAtLoginFailed(underlying) }`. Each case has a `userMessage` (short, plain, actionable) and a `logDescription` (detailed).
- Policy:
  - Never swallowed: every `catch` either presents or logs and recovers, visibly in code (fixes NR-2).
  - Permission problems → onboarding window, not an alert.
  - Capture or export failure → one `NSAlert` *after* the overlays are closed, e.g. "Couldn't save the screenshot. The disk may be full or the folder isn't writable." File name and reason go in the informative text only.
  - Cancelling the Save or Print panel is not an error; the session ends silently, as in the original.
  - Copy gives no feedback on success (original behaviour); a failure shows an alert.
  - Hotkey cannot be registered at launch → no modal at login; the menu item shows no shortcut plus a "Shortcut unavailable — change in Preferences…" item; Preferences shows a warning.
- Logging: `os.Logger` categories `capture`, `export`, `hotkey`, `lifecycle`; paths with `privacy: .private`; image data never logged. No crash reporter.

---

## 4. Detailed design

### 4.1 Shell: menu bar, Preferences, About, onboarding, launch at login

**Status menu** (rebuilt only when the hotkey or permission state changes):

| Item | Key equivalent | Action |
|---|---|---|
| Take screenshot | current hotkey (report §2.3 `putHotkeyToMenuCaption`) | `CaptureCoordinator.start()` after the menu closes |
| Grant Screen Recording Access… | — | only when not granted → onboarding |
| — | | |
| Preferences… | Cmd+, | Preferences window |
| About LightScreenShot | — | About window |
| — | | |
| Quit LightScreenShot | Cmd+Q | `NSApp.terminate` |

- Icon: SF Symbol template (candidate `viewfinder` / `camera.viewfinder`, §10 #1), accessibility label "LightScreenShot".
- **Preferences** (SwiftUI view in an `NSWindow` via `NSHostingController`, opened by `WindowPresenter`; C9): capture-shortcut recorder; image format; JPEG quality; "Save at 1x (downscale Retina)"; "Show Share button"; "Launch at login"; Screen Recording status row with "Open System Settings". Opens with `NSApp.activate()`; the app stays `.accessory`; the hotkey stays registered (D3, NR-1).
- **About**: name, copyright, "Version X (build Y)" from the bundle, acknowledgements (KeyboardShortcuts MIT), one line "No data leaves this Mac".
- **Onboarding** (first run, or whenever permission is missing): 1) why Screen Recording is needed, 2) Grant Access / Open System Settings, 3) Quit & Reopen, 4) "Start LightScreenShot at login" checkbox, 5) the current hotkey. Note about the periodic macOS 15+ prompt.
- **Launch at login**: `LaunchAtLoginService` wraps `SMAppService.mainApp` (`status`, `register()`, `unregister()`). The onboarding checkbox is **always pre-checked** (§10 #6) and registers when the user confirms onboarding. When the app is not running from an Applications folder, a warning hint is shown next to the checkbox (a build in DerivedData or a mounted DMG would register a stale path) suggesting to install first. `.requiresApproval` → message plus `SMAppService.openSystemSettingsLoginItems()`. The Preferences toggle reflects live status, so changes made in System Settings show up.

### 4.2 Capture

**Freeze-frame semantics** (report §1.2, §3.2, §3.3):
- One session per trigger; a trigger during a session is ignored.
- Every display is captured once, in parallel, **before any overlay is shown**; overlays appear together. Target: under 200 ms from hotkey to overlay on a two-display Mac (M1 acceptance: performance test with the fake provider, manual smoke with the live one).
- A screen-configuration change during a session (`NSApplication.didChangeScreenParametersNotification`) cancels it like Esc.
- At session end, panels close and images, documents and history are released.

**Provider protocol (Core)**

```swift
public struct ScreenDescriptor: Sendable, Equatable {
    public let displayID: CGDirectDisplayID      // == NSScreenNumber == SCDisplay.displayID
    public let frame: CGRect                     // Cocoa global points, bottom-left origin
}

public struct CapturedDisplay: Sendable {
    public let screen: ScreenDescriptor
    public let image: CGImage                    // native pixels, top-left origin
    /// Effective pixels per point, derived from the image (correct for scaled modes).
    public var scale: CGFloat { CGFloat(image.width) / screen.frame.width }
}

public enum CaptureError: Error, Equatable, Sendable {
    case permissionDenied, noDisplays, displayNotFound(CGDirectDisplayID), timedOut, captureFailed(String)
}

public protocol ScreenCaptureProviding: Sendable {
    func captureAll(_ screens: [ScreenDescriptor]) async throws -> [CapturedDisplay]
}
```

**`LiveCaptureProvider` (App, ScreenCaptureKit)**
1. `SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)`; map "user declined" to `.permissionDenied`.
2. Exclude own windows except the status item (E2, report §7): `CaptureExclusion.windowsToExclude(content.windows, bundleID:, statusItemLayer:)` (Core, pure) returns the own app's `SCWindow`s whose `windowLayer` is not the status-bar layer. **(verify)** in M1 that the status item keeps appearing in the capture.
3. Per display, in parallel:
   ```swift
   let filter = SCContentFilter(display: scDisplay, excludingWindows: ownWindowsToExclude)
   let info   = SCShareableContent.info(for: filter)          // contentRect (pt), pointPixelScale
   let config = SCStreamConfiguration()
   config.width  = Int((info.contentRect.width  * CGFloat(info.pointPixelScale)).rounded())
   config.height = Int((info.contentRect.height * CGFloat(info.pointPixelScale)).rounded())
   config.captureResolution = .best
   config.showsCursor = false                                 // the original had no cursor either
   config.pixelFormat = kCVPixelFormatType_32BGRA
   config.colorSpaceName = displayColorSpaceName ?? CGColorSpace.sRGB   // from NSScreen.colorSpace?.cgColorSpace?.name
   let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
   ```
4. Match each `SCDisplay` to its `NSScreen` by `displayID`; no match → `.displayNotFound`.

The colour space is set explicitly to the display's (§4.9.4); **(verify)** in M1 that the returned `CGImage.colorSpace` matches it on a Display P3 and an sRGB display. Native pixels by default (§9 #5).

**Coordinate spaces** (all conversions in `CoordinateSpace`, unit-tested):

| Space | Origin | y axis | Used by |
|---|---|---|---|
| Cocoa global | bottom-left of the primary screen | up | `NSScreen.frame`, `NSEvent.mouseLocation`, window frames |
| Quartz global | top-left of the primary screen | down | `CGDisplayBounds`, `SCDisplay.frame` |
| Overlay view local | bottom-left of that screen | up | selection, annotations, toolbars |
| Image pixels | top-left of the captured image | down | `CGImage.cropping(to:)` |

```swift
public enum CoordinateSpace {
    public static func quartzRect(fromCocoa r: CGRect, primaryHeight h: CGFloat) -> CGRect   // y' = h - maxY
    public static func cocoaRect(fromQuartz r: CGRect, primaryHeight h: CGFloat) -> CGRect   // same formula
    /// Selection (view points, y-up) -> image pixel rect (y-down), integral.
    public static func pixelRect(for sel: CGRect, viewHeight: CGFloat, scale: CGFloat) -> CGRect
    /// Snap to the screen's pixel grid; replaces backingAlignedRect (report §3.5).
    public static func snapped(_ r: CGRect, scale: CGFloat) -> CGRect
}
```

Rules: a selection lives on exactly one screen, so mixed DPI never appears in one crop; each overlay uses the scale of its own capture; the selection is snapped on every change so crop size equals the badge; screen-under-mouse uses `NSEvent.mouseLocation` against `screen.frame` (report §3.3 `getActiveScreen`).

### 4.3 Overlay windows

```swift
final class OverlayPanel: NSPanel {
    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = true; backgroundColor = .black; hasShadow = false
        isMovable = false; isReleasedWhenClosed = false; hidesOnDeactivate = false
        animationBehavior = .none; acceptsMouseMovedEvents = true
        // No isFloatingPanel: setting it resets the level to .floating (below full-screen content).
        setFrame(screen.frame, display: false)                 // covers menu bar and notch area
        level = .screenSaver                                    // set last; OverlayWindowTests asserts the final level
    }
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
```

- Show: `orderFrontRegardless()` on every panel, then `makeKey()` on the one under the mouse. `mouseEntered` makes a panel key unless the colour panel is visible (report §3.4).
- Modals (save, print, share): the engine records `NSWorkspace.shared.frontmostApplication`, closes the overlays, activates the app, and re-activates the recorded app when the modal ends (D4).
- Works over full-screen apps, in the current Space, with "Displays have separate Spaces" on or off.

**OverlayView layers** (draw order mirrors report §3.4):

| z | Layer | Content |
|---|---|---|
| 0 | image layer (`CALayer`) | Frozen `CGImage`, `contentsScale = capture.scale`, nearest-neighbour magnification |
| 1 | annotation view | Committed annotations + draft, via `AnnotationRenderer` |
| 2 | dim layer (`CAShapeLayer`) | Black at alpha 0.5, even-odd path `bounds − selection` (= "image at fraction 0.5", report §3.4) |
| 3 | chrome view | Selection frame, 8 handles, size badge, brush circle |
| 4 | subviews | Toolbars, text editor |

Annotations sit below the dim layer: as in the original, strokes outside the selection look dimmed and are not exported.

**Cursors**: crosshair outside the selection and on corner handles; `resizeLeftRight` / `resizeUpDown` on edge handles; open/closed hand inside (report §3.5). Cursor rects may not update in a non-activating panel of an inactive app, so the view uses an `NSTrackingArea` with `.cursorUpdate`, `.mouseMoved`, `.activeAlways` and `.inVisibleRect` and sets the cursor in `cursorUpdate(with:)` / `mouseMoved(with:)` from a pure `CursorResolver` (Core: point + state → cursor kind). M1 verifies cursor changes on macOS 14 and 15 while another app is frontmost. A counting `CursorController` balances every `hide`/`unhide`, so the cursor is always visible after any exit.

### 4.4 Selection

```swift
public enum Handle: CaseIterable, Sendable { case bottomLeft, bottom, bottomRight, right, topRight, top, topLeft, left }
public enum SelectionHit: Equatable, Sendable { case handle(Handle), inside, outside }

public struct Selection: Equatable, Sendable {
    public let rect: CGRect                                    // view points, snapped
    public func handleRects(side: CGFloat = 6) -> [Handle: CGRect]
    public func hitTest(_ p: CGPoint, tolerance: CGFloat = 4) -> SelectionHit
    public func moved(by d: CGVector, within bounds: CGRect) -> Selection
    public func resized(_ h: Handle, to p: CGPoint, within bounds: CGRect) -> Selection   // normalises past the opposite edge
}

public enum SelectionGesture: Equatable, Sendable {
    case creating(anchor: CGPoint), moving(start: CGPoint, original: CGRect), resizing(Handle, original: CGRect)
}

public struct SelectionState: Equatable, Sendable {
    public let displayID: CGDirectDisplayID
    public let selection: Selection?
    public let gesture: SelectionGesture?
    public let preFullscreen: CGRect?
}

public enum SelectionEvent: Sendable {
    case mouseDown(CGPoint, clickCount: Int), mouseDragged(CGPoint), mouseUp(CGPoint)
    case arrow(ArrowKey, resize: Bool, isRepeat: Bool), toggleFullscreen, clear
}
```

Behaviour (all positions clamped to the screen bounds, report §3.5):

**Mouse-down routing** (`EditorReducer`, one rule table, unit-tested per row):

| Active tool | On a handle | Inside the selection | Outside the selection |
|---|---|---|---|
| none (selection mode) | `resizing` | `clickCount == 1`: `moving`; even `clickCount`: toggle full screen | start `creating`; selections on other screens are cleared |
| 0–5 (pencil … marker) | start a draft (no resize) | start a draft (no move, no toggle) | start a draft; the selection is unchanged |
| 6 (text) | on the open box's 6 pt margin: drag the box; elsewhere: commit open text, then open a new box at the point **(verify)** | same | same |

With tools 0–5 the original draws wherever the mouse goes down, clamped to the screen (report §3.5 `mouseDragged:`, §3.8); strokes outside the selection are cropped at export (H14). A mouse-down on another screen's overlay while a tool is active starts a draft there too; only the selection's screen exports it.

Selection mode details:
- Toggle (double-click, Cmd+A, Cmd+F): save the rect in `preFullscreen`, select the screen bounds; a second toggle restores.
- `mouseUp` ends the gesture and shows the toolbars. **(new)** A selection under 2×2 pt after a plain click returns to idle with no toolbars.
- Arrows (report §3.6): reset the tool; step `s` = 1 pt, 2 pt on auto-repeat, for both move and resize. Plain arrows move by `s`. **Shift+arrows move the right/bottom edges**: ← w−s, → w+s, ↑ y+s h−s, ↓ y−s h+s (Cocoa y-up); clamped to w, h ≥ 0 and to bounds.

Chrome (report §3.5): 1 pt white stroke then 1 pt black stroke dashed {3,3}; handles 6×6 pt, black fill, white stroke, on corners and edge midpoints; hit area +4 pt **(new)**.

**Size badge**: `"%dx%d"` in **output pixels**: `rect × scale` when "Save at 1x" is off, `rect × 1` when on. White system font 14 pt on a dark rounded rect, 5 pt above the top-left corner, moved 5 pt inside the corner when that would leave the screen. **(verify)** exact offsets of the original's `getOriginForBadge:` (report §3.5, inferred).

### 4.5 Overlay keyboard (report §4.6)

Cmd shortcuts are handled in `performKeyEquivalent(with:)`, other keys in `keyDown(with:)`, both through `KeyCommandMap` (Core). All keys, letters included, match the physical `keyCode` (ANSI positions, like the original; §10 #4), so shortcuts stay on the same keys on any layout. While the text editor is first responder, it gets text keys first and Esc is intercepted (§4.8). Cmd keys are routed by `TextEditingKeyRouter` (Core) **(new)**; the original's behaviour here is not traced:

| Key while a text box is open | Goes to | Effect |
|---|---|---|
| Cmd+C / Cmd+X / Cmd+V / Cmd+A | text view | Copy / cut / paste / select all inside the box (not Copy image, Close, full-screen toggle) |
| Cmd+Z / Cmd+Shift+Z | text view | Typing undo / redo inside the box; `History` is untouched |
| Cmd+S / Cmd+P | overlay | Commit the text, then Save / Print |
| Esc | overlay | Commit the text, deselect the tool (§9 #4) |

Tests: `TextEditingKeyRouterTests.cmdKeysGoToEditorWhileTextOpen`, `saveAndPrintCommitFirst`.

| Keys | Original | This app |
|---|---|---|
| Esc | Tool active → tool none; else cancel | Same. Open text is **committed** first (§9 #4) |
| Return / Enter | Not bound | Not bound; newline inside the text editor (report §3.8) |
| Cmd+C / Cmd+S / Cmd+P | Copy / Save / Print | Same (beep without a selection) |
| Cmd+X | Close | Same |
| Cmd+A / Cmd+F | Toggle full-screen selection | Same |
| Cmd+Z | Undo; empty stack → tool none | Same, via `History` |
| Cmd+Shift+Z | — | Redo **(new)** |
| Cmd+keypad + / − | Width ±1 in [3, 50] | Same, plus Cmd+= / Cmd+- **(new)** |
| Arrows / Shift+arrows | Move / resize | Same (§4.4) |
| Scroll wheel | Width, or font size over the text box (`scrollingDeltaY`) | Width in [3, 50]; font size in [10, 250]; step **(verify)** (F14) |
| Cmd+D, Cmd+E | Upload, web edit | **Removed**: beep |

Tool selection has no shortcuts (report §4.4).

### 4.6 Toolbars

Subviews of the overlay view (they inherit its level and Space behaviour), shown only on the screen that owns the selection. Built from `NSButton`s with SF Symbols, borderless, on an `NSVisualEffectView` (`.hudWindow`); tooltips show shortcuts; every button has an `accessibilityIdentifier`. Buttons fire only when press and release are on the same button (NR-5).

| Bar | Order (original order kept) | Size |
|---|---|---|
| Action (horizontal) | Share *(optional)*, Print, Copy, Save, Close | 30 pt pitch, 29 pt high (report §4.3) |
| Tools (vertical) | Pencil, Line, Arrow, Ellipse, Rectangle, Marker, Text, Colour swatch, Undo; text-size control shown while the text tool is active | 25 pt pitch, 29 pt wide (report §4.4) |

Clicking the active tool deselects it; the active tool is highlighted; the colour button shows a 16×16 swatch. Bars hide on mouse-down and reappear on mouse-up (report §4.2). Showing or hiding the text-size control changes `toolsSize`, so the layout is recomputed whenever the text tool is selected or deselected (test `ToolbarLayoutTests.relayoutWhenTextSizeControlToggles`).

**Layout** (pure function in Core):

```swift
public struct ToolbarFrames: Equatable, Sendable { public let action: CGRect; public let tools: CGRect }
public enum ToolbarLayout {
    public static let offset: CGFloat = 5                   // report §4.2
    public static func layout(selection: CGRect, bounds: CGRect, actionSize: CGSize, toolsSize: CGSize) -> ToolbarFrames
}
```

Action bar: first candidate fully inside `bounds` (`bounds.contains`, as `rectInsideScreen:`):

| # | x | y (Cocoa, y-up) | Meaning |
|---|---|---|---|
| 0 | `sel.maxX − w − 5` | `sel.minY − h − 5` | Below, right-aligned |
| 1 | same | `sel.maxY + 5` | Above, right-aligned |
| 2 | same | `sel.minY + 5` | Inside, bottom-right |
| 3 | `max(0, sel.maxX − w − 5)` | as 0 | Below, x clamped |
| 4 | `max(0, sel.maxX − w − 5)` | as 1 | Above, x clamped |
| 5 | `sel.maxX − w − 10` | `sel.minY + 5` | Inside, no clamp; forced to `(bounds.minX + 40, bounds.minY)` if still outside |

The original's candidate 5 is `sel.maxX − tb.w − 2·off − share.w` (report §4.2). Only `share.w` becomes 0 here; the `2·off` (= 10) stays, and there is no `max(0, …)` clamp.

Tools bar: first candidate inside `bounds` that does not intersect the action bar:

| # | x | y | Meaning |
|---|---|---|---|
| 0 | `sel.maxX + 5` | `sel.minY + 5` | Right, bottom-aligned |
| 1 | `sel.minX − w − 5` | same | Left |
| 2 | `sel.maxX − w − 5` | same | Inside right edge |
| 3 | as 0 | `clamp(y, bounds.minY, bounds.maxY − h)` | Right, y clamped |
| 4 | as 1 | same clamp | Left, y clamped |
| 5 | as 2 | `max(action.maxY + 5, sel.minY + 5)`, clamped to `bounds.maxY − h` | Inside, above the action bar |

**(verify)** rows 3–5 approximate the original formulas (report §4.2); compare before freezing. **Near-full-screen rule** (report §4.2, where it fires when the main and share bars both sit inside the selection): if the **chosen** action frame lies inside the selection, re-lay out with action 5 and tools 5. Recomputed on every selection change.

### 4.7 Annotation model

```swift
public struct RGBAColor: Equatable, Hashable, Codable, Sendable {
    public let red, green, blue, alpha: Double               // sRGB
    public static let defaultRed = RGBAColor(red: 1, green: 0, blue: 0, alpha: 1)   // report §2.6
    public func withAlpha(_ a: Double) -> RGBAColor
}
public struct StrokeStyle: Equatable, Sendable { public let color: RGBAColor; public let width: CGFloat }
public enum Tool: Int, CaseIterable, Sendable { case pencil = 0, line, arrow, ellipse, rectangle, marker, text }  // original IDs

public struct FreehandShape: Equatable, Sendable { public let points: [CGPoint]; public let style: StrokeStyle }
public struct SegmentShape:  Equatable, Sendable { public let start, end: CGPoint; public let style: StrokeStyle }
public struct BoxShape:      Equatable, Sendable { public let rect: CGRect; public let style: StrokeStyle }   // normalised
public struct TextShape:     Equatable, Sendable { public let origin: CGPoint; public let string: String
                                                   public let fontSize: CGFloat; public let color: RGBAColor }

public enum AnnotationKind: Equatable, Sendable {
    case pencil(FreehandShape), marker(FreehandShape), line(SegmentShape), arrow(SegmentShape)
    case rectangle(BoxShape), ellipse(BoxShape), text(TextShape)
}
public struct Annotation: Equatable, Identifiable, Sendable {
    public let id: UUID; public let displayID: CGDirectDisplayID; public let kind: AnnotationKind
    public var bounds: CGRect { get }                         // includes stroke width / arrow head
}
public struct AnnotationDocument: Equatable, Sendable {
    public let items: [Annotation]
    public static let empty = AnnotationDocument(items: [])
    public func appending(_ a: Annotation) -> AnnotationDocument
    public func replacing(_ id: UUID, with a: Annotation) -> AnnotationDocument
}
```

Coordinates are overlay-view points; flattening applies scale. The marker stores its colour with alpha 0.3 (report §3.8) and the path is stroked once, so overlaps do not darken.

**Drafts**: during a drag, `EditorState.draft` is built from tool, points and current style, drawn by the same renderer, committed on mouse-up via `history.committing(doc.appending(draft))`. Discarded **(new)**: pencil/marker with fewer than 2 points; shapes whose largest dimension is under 1 pt (the original commits every mouse-up, report §3.8). While a tool is active, the cursor is hidden from mouse-down to mouse-up and a 1 pt black brush circle of diameter = width follows the pointer (report §3.8). Drawing is clamped to the screen, not to the selection (report §3.8).

**Rendering** (`AnnotationRenderer`, Core Graphics, shared by overlay and export):

| Shape | Rule (report §3.8) |
|---|---|
| Pencil | One `CGPath` through the points, round caps and joins |
| Line | Stroke plus filled dots of radius `0.45·w` at both ends |
| Arrow | θ = direction tip→tail; head length `L = 4w + 15`; wings at θ ± π/16; filled head; shaft from tail to `3w + 15` before the tip only when `length² > L²` |
| Rectangle / Ellipse | `CGPath(rect:)` / `CGPath(ellipseIn:)` of the normalised rect, stroked |
| Marker | As pencil, colour alpha 0.3 |
| Text | `CTFramesetter`, system font at `fontSize`, at `origin`, line-fragment padding 0 to match the editor |

```swift
public struct ArrowGeometry: Equatable, Sendable {
    public let shaft: (CGPoint, CGPoint)?   // nil when shorter than the head
    public let head: [CGPoint]              // filled triangle
}
```

**History**:

```swift
public struct History<State: Equatable & Sendable>: Equatable, Sendable {
    public let past: [State]; public let present: State; public let future: [State]; public let limit: Int
    public init(_ initial: State, limit: Int = 100)
    public func committing(_ s: State) -> History   // clears future, trims past to limit
    public func undone() -> History?                // nil when nothing to undo
    public func redone() -> History?
    public var canUndo: Bool { get }; public var canRedo: Bool { get }
}
```

One committed annotation (including one text commit) is one step. Cmd+Z and the Undo button call `undone()`; when nothing is left to undo, the tool resets to none (report §4.6).

**Undo while a text box is open (new)**: Cmd+Z goes to the text view (typing undo, §4.5). The toolbar Undo button closes the open box and discards its text without touching `History`; the next Undo pops `History` as usual. Test `EditorReducerTests.undoButtonWithOpenTextDiscardsBoxOnly`.

**Hit-testing** (`AnnotationHitTester.hit(_:in:tolerance:) -> UUID?`, stroked-path containment with tolerance; text uses bounds) is used in v1 only to reopen existing text for editing (H16).

### 4.8 Text tool (report §3.8)

- A click with the text tool creates a `TextBoxView` with an `NSTextView`: no background, zero insets, line-fragment padding 0, grows with content, minimum width 60 pt, system font at `fontSize` (default **24 pt**), text and caret in the current colour.
- A 6 pt margin shows the open hand; dragging it moves the box (closed hand), like the original's draggable `TextField`.
- Return and Tab insert literally.
- **Commit triggers**: a click elsewhere with the text tool (report §3.8: commits and hides the field; whether that same click also starts a new box is **(verify)**, v1 starts one), a tool change, Esc, any export action, session end. Empty or whitespace-only text is discarded. A commit adds one `.text` annotation and removes the editor.
- **Esc commits** (§9 #4): in `textView(_:doCommandBy:)`, on `cancelOperation(_:)` commit, set the tool to none, return `true`. Esc cancels the session only when no text is open and no tool is active.
- Scroll over the box or the toolbar size control changes font size ±1 in [10, 250]; colour and size changes apply to the open box immediately (§9 #16).

### 4.9 Export pipeline

#### 4.9.1 Order (mirrors report §4.3: crop, hide, act)

1. Commit open text and set the tool to none (`endDrawing`).
2. Compose the final `CGImage` (one crop + one vector pass).
3. Close all overlays.
4. Run the action. Encoding runs off the main actor; pasteboard and panels on main.

#### 4.9.2 Composition

```swift
public enum OutputScale: Sendable { case native, oneX }      // "Save at 1x" off/on (§9 #5)
public struct ExportRequest: Sendable {
    public let capture: CapturedDisplay
    public let selection: CGRect                              // view points, snapped
    public let annotations: AnnotationDocument                // already filtered to this display
    public let outputScale: OutputScale
}
```

1. `pixelRect(for: selection, viewHeight: frame.height, scale: capture.scale)`; `capture.image.cropping(to:)`; empty → `.emptySelection`.
2. `CGContext` of the pixel size, the capture's colour space, `noneSkipLast` (opaque output).
3. Draw the crop at `(0, 0, w, h)`; then `scaleBy(capture.scale)`, `translateBy(−sel.minX, −sel.minY)` (both y-up); draw annotations.
4. `.oneX` with `scale > 1`: redraw into `(w/scale).rounded() × (h/scale).rounded()` with high interpolation (fixes NR-4).

#### 4.9.3 Encoding

```swift
public enum ImageFormat: Equatable, Sendable {
    case png, jpeg(quality: Double)                           // 0.1...1.0, default 0.9
    public var utType: UTType { get }                         // .png / .jpeg
    public var fileExtension: String { get }                  // "png" / "jpg"
}
```

ImageIO `CGImageDestinationCreateWithData` / `AddImage` / `Finalize`; JPEG sets `kCGImageDestinationLossyCompressionQuality`. DPI metadata `72 × pixelsPerPoint` (144 at native 2×, 72 at 1×) so Retina files open at point size, like macOS screenshots.

#### 4.9.4 Colour space

The capture is requested in the display's colour space (`SCStreamConfiguration.colorSpaceName`, §4.2; **(verify)** in M1); the composite uses `capture.image.colorSpace` and the encoder embeds that ICC profile. `ImageEncoderTests.embedsCaptureColorProfileAndDPI` uses a fake capture in Display P3 and asserts the decoded file's profile is Display P3, not sRGB. Annotation colours are sRGB and converted by Core Graphics. No lossy conversion at export.

#### 4.9.5 Copy

One `NSPasteboardItem` with `.png` and `.tiff` data, both from the composed image, after `clearContents()` (report §4.7, §7). Always the full-quality image; the format preference does not apply.

#### 4.9.6 Save

- `NSSavePanel`: name `"Screenshot at MMM dd HH-mm-ss.<ext>"` (report §4.7; `FileNamer`, injected `Clock`, current locale, no `:` or `/`); `allowedContentTypes = [format.utType]` with an accessory popup to switch PNG/JPEG for this save; `canCreateDirectories = true`. `directoryURL` is not forced, so the panel's own last-folder memory applies (works sandboxed, no bookmark needed).
- Write with `.atomic`; the panel confirms overwrites.
- Error → alert with file name and `localizedDescription` (NR-2).

#### 4.9.7 Print (report §4.7)

`NSImage(cgImage:size:)` at point size in an `NSImageView`; copy of `NSPrintInfo.shared` with fit pagination and centring; `NSPrintOperation` with the print panel, after activating the app. Needs the `print` entitlement.

#### 4.9.8 Share (optional local replacement for report §4.5)

- Shown when `showShareButton` is true; compiled out with `-D NO_SHARE` (§10 #3).
- The image is encoded in the preferred format and written to `FileManager.default.temporaryDirectory` under its default name; the file URL is shared (AirDrop, Mail, Messages, Notes…). The OS purges the temporary folder (D8).
- `NSSharingServicePicker` needs an anchor view and the overlay is already closed: a 1×1 transparent `ShareAnchorPanel` is placed at the Share button's screen position (`.floating`), the app activates, `picker.show(relativeTo: .zero, of: anchorView, preferredEdge: .minY)`. The panel closes in `sharingServicePicker(_:didChoose:)` (also called with `nil` on cancel).
- No network entitlement needed; sharing services run outside the app.

```swift
@MainActor public protocol ExportActionPerforming {
    func copy(_ image: CGImage) async throws
    func save(_ image: CGImage, suggested: ImageFormat, pixelsPerPoint: CGFloat) async throws -> URL?   // nil = cancelled
    func print(_ image: CGImage, pointSize: CGSize)
    func share(_ image: CGImage, format: ImageFormat, anchorOnScreen: CGPoint) async throws
}
public enum ExportAction: Sendable { case copy, save, print, share(anchor: CGPoint) }
```

---

## 5. Milestones

Every milestone follows the same TDD loop: write the listed tests, watch them fail, implement, pass, refactor, keep coverage ≥ 80%. A milestone closes only when its acceptance criteria pass on Apple silicon with macOS 14 and with macOS 15 or later.

### M0: Skeleton, menu bar, global hotkey

Scope: arm64-only `LSUIElement` app with status item and menu; registers Cmd+Shift+9; the coordinator stub logs "capture requested".

Tests first:
- [ ] `HotkeyTests.defaultShortcutIsCmdShift9WhenUnset` (report §2.2 step 4)
- [ ] `HotkeyTests.persistedShortcutRoundTrips`
- [ ] `HotkeyTests.clearedShortcutStaysClearedAfterRelaunch`, `aKeyShortcutIsNotReseeded` (C1, C8)
- [ ] `ShortcutValidatorTests.requiresCmdOrCtrlUnlessFunctionKey`, `optionOnlySpaceEscAllowedOnMacOS14RejectedOn15` (report §2.4, C6)
- [ ] `HotkeyTests.registrationFailureSurfacesMenuWarning` (fake `HotkeyService`)
- [ ] `MenuTests.takeScreenshotItemShowsCurrentShortcut` (report §2.3; NR-8)
- [ ] `AppLifecycleTests.reopenTriggersCaptureRequest` (report §2.2)
- [ ] `AppLifecycleTests.quitRemovesStatusItemAndTerminates` (A7, fake terminator)

Tasks:
- [ ] Xcode project: Swift 6 mode, strict concurrency complete, macOS 14.0, `ARCHS=arm64`, hardened runtime, `Config/Base.xcconfig`.
- [ ] Info.plist and entitlements per §3.10 (**no `network.client`**).
- [ ] `Packages/Core`, `AppTests`, `AppUITests`; shared scheme with coverage on.
- [ ] Status item (SF Symbol) and menu per §4.1.
- [ ] `HotkeyService` protocol + KeyboardShortcuts implementation.
- [ ] `scripts/check-offline.sh` wired into the build.

Acceptance: `lipo -archs` prints `arm64` only; no Dock icon; hotkey and menu reach the coordinator; `codesign -d --entitlements -` shows no network entitlement.

### M1: Capture service and overlay windows

Scope: frozen-frame capture of every display with ScreenCaptureKit; one dimmed overlay per screen (report §3.2–3.4, §9 #7); Esc cancels.

Tests first:
- [ ] `CaptureCoordinatorTests.capturesEveryDisplayOncePerSession` (fake provider, 2 displays)
- [ ] `CaptureCoordinatorTests.secondRequestWhileActiveIsIgnored` (report §1.2)
- [ ] `CaptureCoordinatorTests.permissionDeniedShowsOnboardingAndNoOverlay`
- [ ] `CaptureCoordinatorTests.cancelDuringCaptureDiscardsResult`
- [ ] `CaptureCoordinatorTests.timeoutReturnsToIdleWithAlert`
- [ ] `CoordinateSpaceTests.cocoaQuartzAndPixelConversionsAcrossMixedScaleDisplays` (1×, 2×, 3×, negative-origin secondary)
- [ ] `OverlayWindowTests.levelCollectionBehaviorAndKeyability` (asserts the **final** `level == .screenSaver` after init)
- [ ] `OverlayWindowTests.mouseEnteredMakesKeyUnlessColorPanelVisible` (E5)
- [ ] `CaptureExclusionTests.excludesOwnWindowsButKeepsStatusItem` (E2)
- [ ] `CursorControllerTests.hideUnhideBalancedOnEveryExit` (success, cancel, error, screen change; §3.8 invariant, H12)
- [ ] `CursorResolverTests.cursorForEachHitRegion`
- [ ] `OverlaySessionTests.screenParametersChangeCancelsSession`
- [ ] Performance: `CaptureLatencyTests.hotkeyToOverlayUnder200ms` (fake provider, 2 displays, median of 10)
- [ ] UI: `OverlayUITests.escCancelsAndClosesAllOverlays`

Tasks:
- [ ] `LiveCaptureProvider` (§4.2) with app exclusion and native pixel size.
- [ ] `FakeCaptureProvider`: generated checkerboard with marker pixels at known coordinates; scriptable failures.
- [ ] `OverlayPanel` + `OverlayView` image and dim layers (§4.3).
- [ ] Verify keyboard focus with the non-activating panel on macOS 14 and 15 (D4 fallback if needed).
- [ ] Verify cursor updates via the tracking area while another app is frontmost (§4.3).
- [ ] Verify (§4.2): status item still visible in the capture; `CGImage.colorSpace` equals the requested display colour space.
- [ ] Debug launch arguments (§6.3).

Acceptance: overlays cover every display, including a full-screen app's Space, without switching Spaces; the frozen image matches at native resolution; after Esc, phase is `.idle` and every overlay panel has `isVisible == false` before the Esc handler returns (integration test), and the UI test finds no overlay window 100 ms after Esc; hotkey-to-overlay median under 200 ms with the fake provider and in the manual smoke with the live provider.

### M2: Selection

Scope: drag, move, 8 handles, full-screen toggle, arrows, Shift+arrows, size badge, cursors, one selection across screens (report §3.5, §3.6, §4.6).

Tests first (Core):
- [ ] `SelectionTests.dragNormalizesRectInAnyDirection`
- [ ] `SelectionTests.hitTestReturnsHandleForCornersAndEdgeMidpoints`
- [ ] `SelectionTests.resizeFromEachHandleKeepsOppositeEdgeFixed`
- [ ] `SelectionTests.moveClampsToScreenBounds`
- [ ] `SelectionTests.arrowMoves1ptAnd2ptOnRepeat`
- [ ] `SelectionTests.shiftArrowsResizeFromRightBottomEdge1ptAnd2ptOnRepeat`
- [ ] `EditorReducerTests.mouseDownRoutingTable` (every row of §4.4: no tool / tools 0–5 / text × handle / inside / outside)
- [ ] `SelectionTests.toggleFullscreenSavesAndRestoresPreviousRect`
- [ ] `SelectionTests.tinyClickSelectionReturnsToIdle`
- [ ] `SizeBadgeTests.showsPixelsAtNativeScale`, `showsPointsWhenSaveAt1x`, `badgeOriginStaysOnScreen`
- [ ] `OverlaySessionTests.newSelectionOnOneScreenClearsOthers` (report §3.3)
- [ ] UI: `SelectionUITests.dragCreatesSelectionAndBadgeShowsSize`, `doubleClickSelectsFullScreen`, `cmdAToggles`, `arrowKeysMoveSelection`

Acceptance: every rule in report §3.5–3.6 has a test; the badge equals the exported size (checked again in M5).

### M3: Toolbars and layout

Scope: action and tools bars, placed per §4.6, hidden while the mouse is down.

Tests first:
- [ ] `ToolbarLayoutTests.actionBarCandidatesInOrder` (types 0–5, offset 5)
- [ ] `ToolbarLayoutTests.toolsBarRightThenLeftThenInside`
- [ ] `ToolbarLayoutTests.nearFullscreenSelectionPlacesBarsInside` (fires when the chosen action frame lies inside the selection)
- [ ] `ToolbarLayoutTests.candidate5IsMaxXMinusWidthMinus10Unclamped`
- [ ] `ToolbarLayoutTests.relayoutWhenTextSizeControlToggles`
- [ ] `ToolbarStateTests.toolbarStateIsDerivedFromEditorState` (NR-6)
- [ ] `ToolbarLayoutTests.barsNeverIntersectOrLeaveScreen` (property-style, random rects, fixed seed)
- [ ] `EditorReducerTests.selectingActiveToolAgainDeselects` (report §4.4)
- [ ] UI: `ToolbarUITests.toolbarsAppearAfterSelectionAndHideDuringDrag`, `pressOnOneButtonReleaseOnAnotherFiresNothing` (NR-5)

Acceptance: bars stay fully on screen for selections at every edge and corner of each display, including a portrait secondary display.

### M4: Drawing tools

Model first (M4.0), then one sub-milestone per tool. Golden-image tests render each tool into a fixed 200×200 context and compare with PNGs in `Packages/Core/Tests/CoreTests/Golden/` with a small per-channel tolerance.

| Sub | Scope | Tests first |
|---|---|---|
| M4.0 | Document, `History`, reducer wiring | `AnnotationDocumentTests.appendReturnsNewDocument`; `HistoryTests.undoRemovesLast`, `undoOnEmptyIsNil`, `redoClearedOnCommit`, `depthCappedAt100`; `EditorReducerTests.undoToEmptyResetsTool` (report §4.6, NR-7) |
| M4.1 | Pencil | `PencilTests.pathRecordsPointsAndWidth`, golden |
| M4.2 | Line | `LineTests.endDotsRadius045w`, golden |
| M4.3 | Arrow | `ArrowGeometryTests.headLength4wPlus15`, `wingsAtPiOver16`, `shaftOnlyWhenLongerThanHead`, golden |
| M4.4 | Rectangle / Ellipse | `ShapeTests.normalizedRectFromAnyDragDirection`, golden |
| M4.5 | Marker | `MarkerTests.usesColorAtAlpha03`, `overlapsDoNotDarken` |
| M4.6 | Text | `TextToolTests.default24pt`, `fontSizeClamped10to250`, `escCommitsNonEmptyText` (§9 #4), `escWithEmptyTextDiscards`, `returnInsertsNewline`, `clickElsewhereCommits`, `toolChangeCommits`, `exportCommitsOpenText`, `clickOnExistingTextReopensIt`; `TextEditingKeyRouterTests.cmdKeysGoToEditorWhileTextOpen`, `saveAndPrintCommitFirst`; `EditorReducerTests.undoButtonWithOpenTextDiscardsBoxOnly`; `OverlaySessionTests.sessionEndTearsDownTextEditor` (NR-11) |
| M4.7 | Colour + width | `WidthTests.clampedTo3and50`, `scrollAndCmdKeysAdjustWidth`, `colorPersistsAcrossSessionsAndScreens`; `ColorPanelTests.levelAboveOverlayAndRestored` |

UI: `DrawingUITests.drawArrowThenUndoRestoresImage`, `textToolTypeEscCommits`, `redoReappliesStroke`.

Acceptance: all constants match report §3.8; undo restores the exact pre-stroke pixels (compared via flattened exports).

### M5: Export actions

Scope: Copy, Save, Print, Close, optional Share (report §4.3, §4.7).

Tests first:
- [ ] `ImageFlattenerTests.cropAtNativePixels` (2×: 100×50 pt → 200×100 px)
- [ ] `ImageFlattenerTests.saveAt1xUsesOneOverScale` (3× fake → point size; NR-4)
- [ ] `ImageFlattenerTests.includesAnnotationsInOrderAndClipsOutside`
- [ ] `ImageEncoderTests.pngIsDefault`, `jpegUsesConfiguredQuality`, `embedsCaptureColorProfileAndDPI`
- [ ] `FileNamerTests.defaultNamePattern` (injected `Clock`)
- [ ] `KeyCommandMapTests.cmdKeysMapToActions` (S/C/X/P/A/F/Z/Shift-Z; D and E unmapped)
- [ ] Integration: `FileExportIntegrationTests.writesDecodableFileToTempDir`, `writeFailureShowsAlertAndReturnsToIdle`; `PasteboardIntegrationTests.writesPNGAndTIFF` (private named pasteboard); `PrintExporterTests.printInfoFitsAndCenters`; `ShareExporterTests.writesTempFileAndHidesWhenDisabled`
- [ ] UI: `ExportUITests.cmdCCopiesAndClosesOverlay`, `cmdSOpensSavePanelWithDefaultName`, `closeButtonDiscards`, `savePanelReopensInLastFolder` (I3; also in `MANUAL_SMOKE.md`)

Acceptance: exported pixel size equals the badge; a marker pixel from the fake image lands at the expected coordinate.

### M6: Preferences and About

Tests first:
- [ ] `PreferencesStoreTests.defaultsRegistered` (PNG, 0.9, saveAt1x false, share hidden)
- [ ] `PreferencesStoreTests.invalidStoredValuesFallBackToDefaults`
- [ ] `PreferencesHotkeyTests.hotkeyRegisteredWhilePrefsOpenAndAfterAnyClose` (close button, Cmd+W, deactivation; NR-1)
- [ ] `PreferencesActivationTests.staysAccessoryWhilePrefsOpen` (D3)
- [ ] `HotkeyTests.systemShortcutConflictShowsInlineError` (C7: Cmd+Shift+3/4/5 and app-menu conflicts)
- [ ] UI: `PreferencesUITests.changeFormatToJPEGAffectsSavePanel`, `aboutShowsVersionAndLicences`; `AboutUITests.aboutHasNoLinks` (NR-9)

Acceptance: every preference persists across relaunch; the hotkey works right after Preferences closes by any path.

### M7: Launch at login

Tests first (fake `LaunchAtLoginControlling`):
- [ ] `LoginItemTests.onboardingConfirmRegistersWhenRunningFromApplications`
- [ ] `LoginItemTests.notInApplicationsStartsUncheckedWithHint`
- [ ] `LoginItemTests.requiresApprovalOpensSystemSettings`
- [ ] `LoginItemTests.toggleReflectsServiceStatusNotStoredBool`

Acceptance: after install and first run, the app relaunches at next login; the toggle matches System Settings › General › Login Items.

### M8: Permission onboarding

Tests first (fake `ScreenPermissionChecking`):
- [ ] `PermissionFlowTests.preflightGrantedSkipsOnboarding`
- [ ] `PermissionFlowTests.deniedShowsOnboardingWithOpenSettingsAction`
- [ ] `PermissionFlowTests.requestCalledOnlyOnceThenDeepLink`
- [ ] `PermissionFlowTests.grantedNeedsRelaunchOffersQuitAndReopen`
- [ ] `RelaunchTests.quitAndReopenOpensNewInstanceThenTerminates` (fake `Relaunching`; error path shows an alert)
- [ ] `PermissionFlowTests.captureDeclinedDuringSessionRoutesToOnboarding`
- [ ] `MenuTests.grantAccessItemVisibleOnlyWhenNotGranted` (B13)
- [ ] UI: `OnboardingUITests.firstRunShowsPermissionLoginItemAndHotkeySteps`

Acceptance: `PermissionFlowTests` cover every permission state (never asked, denied, granted but not yet effective, granted) and in each the onboarding shows at least one enabled action that leads to the next state; on a clean account (after `./scripts/reset-tcc.sh`) the first hotkey press reaches a working capture with at most one relaunch.

### M9: Packaging and distribution

Tasks:
- [ ] Scripts and Makefile per §7.
- [ ] New app icon as **original artwork** (Apple's SF Symbols licence forbids symbols in app icons and logos; SF Symbols are used only inside the UI); optional DMG background. No original artwork from the original app.
- [ ] `LICENSES/` and About acknowledgements; no stray headers or template files in the bundle (NR-16).
- [ ] README install section, relative to the project root; mention TCC re-grant for ad-hoc builds and the macOS 15+ periodic prompt.
- [ ] `Tests/MANUAL_SMOKE.md`.

Acceptance: `make dist` on a clean checkout produces a self-signed DMG; `codesign --verify --deep --strict` passes on the installed app; the Screen Recording grant survives a rebuild + reinstall with the same certificate. (Developer ID / notarization path remains optional and is not required for done.)

---

## 6. Testing

### 6.1 Strategy

| Layer | What | How |
|---|---|---|
| Unit (Core) | Coordinate conversion, snapping, selection reducer, handles, keyboard move/resize, toolbar layout, annotation document, history, arrow/line math, text clamps, hit-testing, flatten/scale/encode, file naming, preferences validation, key mapping | `swift test` in `Packages/Core` for a fast loop; also inside `xcodebuild test`. Table-driven and property-style; golden PNGs for rendering |
| Integration (app-hosted) | `CaptureCoordinator` with `FakeCaptureProvider` (multi-display, mixed scale, denied, timeout, cancel), file export to a temp dir, pasteboard on a private `NSPasteboard(name:)`, print-info setup, `PreferencesStore` on a suite-named `UserDefaults`, overlay window configuration, failure injection leaving `.idle` + no overlays + visible cursor | Swift Testing in a test bundle hosted by the app; every external system behind a protocol; fakes record calls |
| UI / E2E | Select, move, resize, toolbars, each tool, text Esc commit, undo/redo, copy/save/close, Esc cancel, Preferences, onboarding | XCUITest with the launch arguments below. The global hotkey itself is not UI-tested; capture starts via `-UITestStartCapture` or the status menu |
| Performance | Hotkey-to-overlay time with the fake provider (< 200 ms, M1); 6K PNG encode off main | XCTest `measure` blocks, baselines committed |
| Manual smoke (per release) | Real SCK on 1 and 2 displays, Retina + 1× external, full-screen Space, Stage Manager, real hotkey, TCC first run, launch at login after reboot, macOS 15 re-confirmation prompt | `Tests/MANUAL_SMOKE.md` |

### 6.2 Seams (protocols in Core, real adapters in App, fakes in tests)

`ScreenCaptureProviding`, `ScreenPermissionChecking`, `HotkeyService`, `LaunchAtLoginControlling`, `PasteboardWriting`, `ExportActionPerforming`, `Clock`, and `PreferencesStore` over an injectable `UserDefaults`. The real `LiveCaptureProvider`, `SMAppService` adapter and KeyboardShortcuts adapter are thin (< ~80 lines each) and covered by the manual smoke test.

### 6.3 Debug launch arguments (compiled only under `#if DEBUG`)

| Argument | Effect |
|---|---|
| `-UITestFakeCapture` | Inject `FakeCaptureProvider` (no TCC needed in CI) |
| `-UITestPermission granted\|denied` | Inject a fake permission checker |
| `-UITestResetDefaults` | Use a fresh, suite-named `UserDefaults` |
| `-UITestStartCapture` | Start a capture right after launch |
| `-UITestStubLoginItem` | Inject a login item that is never registered (UI runs must not register the test build with `SMAppService`) |

### 6.4 Coverage gate

- Gate: **≥ 80% line coverage** over the app and Core targets from unit + integration tests. Core targets ≥ 90% (geometry, annotation and export logic aim for ~95%).
- Logic stays out of views: hit-testing, cursor choice, key routing, toolbar layout and state, text commit rules and all editor transitions live in Core (`EditorReducer`, `CursorResolver`, `KeyCommandMap`, `TextEditingKeyRouter`, `ToolbarLayout`), so the gate measures them.
- Excluded from the gate, by file name in `coverage.sh`: the thin real adapters of §6.2 (`LiveCaptureProvider`, the `SMAppService` and KeyboardShortcuts adapters) and the pure view/drawing shells covered by UI tests: `OverlayView`, `SelectionRenderer`, `TextBoxView`, `ActionToolbarView`, `ToolsToolbarView`, `PreferencesView`, `AboutView`, `OnboardingView`.
- UI tests run in a separate job; they add to the report but not the gate.

```bash
make coverage
```

`scripts/coverage.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"            # ROOT_DIR, APP_NAME, BUNDLE_ID
RESULT="$ROOT_DIR/build/TestResults-$(date +%Y%m%d-%H%M%S).xcresult"
THRESHOLD="${COVERAGE_THRESHOLD:-0.80}"
EXCLUDED="LiveCaptureProvider.swift LaunchAtLoginAdapter.swift KeyboardShortcutsAdapter.swift OverlayView.swift SelectionRenderer.swift TextBoxView.swift ActionToolbarView.swift ToolsToolbarView.swift PreferencesView.swift AboutView.swift OnboardingView.swift"

xcodebuild test \
  -project "$ROOT_DIR/$APP_NAME.xcodeproj" -scheme "$APP_NAME" \
  -destination 'platform=macOS,arch=arm64' \
  -enableCodeCoverage YES -resultBundlePath "$RESULT" \
  -skip-testing:AppUITests

xcrun xccov view --report --json "$RESULT" > "$RESULT.coverage.json"
LINE_COV="$(python3 -I -c '
import json,sys
d=json.load(open(sys.argv[1])); targets=(sys.argv[2]+".app","Core"); excl=set(sys.argv[3].split())
f=[x for t in d["targets"] if t["name"] in targets for x in t["files"] if x["name"] not in excl]
c=sum(x["coveredLines"] for x in f); n=sum(x["executableLines"] for x in f)
print(f"{c/n:.4f}")' "$RESULT.coverage.json" "$APP_NAME" "$EXCLUDED")"
echo "Line coverage: $LINE_COV (threshold $THRESHOLD)"
python3 -I -c "import sys; sys.exit(0 if float('$LINE_COV') >= float('$THRESHOLD') else 1)"
```

Per-file report: `xcrun xccov view --report --files-for-target Core <result bundle>`. Each run writes a new timestamped result bundle; old bundles are left in place.

---

## 7. Build, signing and install

### 7.1 Configuration

Configuration comes from the environment; nothing machine-specific is committed.

| Variable | Values | Default |
|---|---|---|
| `SIGN_MODE` | `adhoc` \| `selfsigned` \| `developer-id` | `selfsigned` |
| `SIGN_IDENTITY` | Developer ID or self-signed certificate name | — |
| `NOTARY_PROFILE` | keychain profile from `xcrun notarytool store-credentials` | — |
| `INSTALL_DIR` | install target | `/Applications` |

**Name and bundle id** live only in `Config/Base.xcconfig` (`APP_NAME`, `BUNDLE_ID`). Scripts and the Makefile never spell them; every script sources `scripts/config.sh`, which reads them from the xcconfig.

**System-path exception.** The portability rule bans machine-specific paths. Two fixed *system* locations remain because macOS defines them: `/Applications` as the default `INSTALL_DIR` (overridable) and the `/Applications` symlink inside the DMG (required for drag-to-install). Tools are called from `PATH` (`plutil`, `codesign`, `hdiutil`), never by absolute path.

### 7.2 Makefile (wrapper only)

```make
.PHONY: test coverage check build sign notarize dmg install dist
.NOTPARALLEL:                     # dist steps must run in order, also under make -j
test:      ; ./scripts/test.sh
coverage:  ; ./scripts/coverage.sh
check:     ; ./scripts/check-offline.sh
build:     ; ./scripts/build.sh
sign:      ; ./scripts/sign.sh
notarize:  ; ./scripts/notarize.sh app
dmg:       ; ./scripts/package-dmg.sh
install:   ; ./scripts/install.sh
dist:
	./scripts/check-offline.sh
	./scripts/coverage.sh
	./scripts/build.sh
	./scripts/sign.sh
	./scripts/notarize.sh app
	./scripts/package-dmg.sh
	./scripts/notarize.sh dmg
```

`dist` runs its steps as one sequential recipe, so it does not depend on prerequisite order.

### 7.3 Scripts

Every script starts with the same two lines (`SCRIPT_DIR`, then `source "$SCRIPT_DIR/config.sh"`).

**`scripts/config.sh`** (sourced, not executed): derives everything from the xcconfig and the script location.

```bash
# shellcheck shell=bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
XCCONFIG="$ROOT_DIR/Config/Base.xcconfig"
xcconfig_value() { sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\([^[:space:]/]*\).*/\1/p" "$XCCONFIG" | head -1; }
APP_NAME="$(xcconfig_value APP_NAME)"
BUNDLE_ID="$(xcconfig_value BUNDLE_ID)"
[[ -n "$APP_NAME" && -n "$BUNDLE_ID" ]] || { echo "error: APP_NAME or BUNDLE_ID missing in Config/Base.xcconfig" >&2; exit 1; }
ARCHIVE="$ROOT_DIR/build/$APP_NAME.xcarchive"
BUILT_APP="$ARCHIVE/Products/Applications/$APP_NAME.app"
```

**`scripts/test.sh`**: `swift test` in `Packages/Core`, then `xcodebuild test -project "$ROOT_DIR/$APP_NAME.xcodeproj" -scheme "$APP_NAME" -destination 'platform=macOS,arch=arm64'`.

**`scripts/reset-tcc.sh`**: `tccutil reset ScreenCapture "$BUNDLE_ID"` (the user runs it explicitly; it resets only this app's grant).

**`scripts/build.sh`**: unsigned Release archive, arm64 only.

```bash
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
mkdir -p "$ROOT_DIR/build"

xcodebuild archive \
  -project "$ROOT_DIR/$APP_NAME.xcodeproj" -scheme "$APP_NAME" -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$ARCHIVE" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO   # signing happens in sign.sh

[[ "$(lipo -archs "$BUILT_APP/Contents/MacOS/$APP_NAME")" == "arm64" ]] || { echo "error: not arm64-only" >&2; exit 1; }
echo "$BUILT_APP"
```

**`scripts/sign.sh`**: one path for all modes, always hardened runtime.

```bash
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
APP="${1:-$BUILT_APP}"
ENT="$ROOT_DIR/Config/$APP_NAME.entitlements"
MODE="${SIGN_MODE:-selfsigned}"

case "$MODE" in
  adhoc)        ID="-";                  TS="--timestamp=none" ;;
  selfsigned)   ID="${SIGN_IDENTITY:?}"; TS="--timestamp=none" ;;   # stable requirement: TCC grant survives rebuilds
  developer-id) ID="${SIGN_IDENTITY:?}"; TS="--timestamp" ;;
  *) echo "error: unknown SIGN_MODE=$MODE" >&2; exit 1 ;;
esac

# SwiftPM dependencies link statically; no nested code expected. Sign inside-out if that changes; never --deep.
codesign --force --options runtime "$TS" --entitlements "$ENT" --sign "$ID" "$APP"
codesign --verify --strict --verbose=2 "$APP"
if codesign -d --entitlements - "$APP" 2>/dev/null | grep -q 'network'; then
  echo "error: network entitlement present" >&2; exit 1
fi
if [[ "$MODE" == "adhoc" ]]; then
  echo "note: ad-hoc signatures change on every build; macOS will ask for Screen Recording again."
fi
```

**`scripts/notarize.sh`**: Developer ID only; app first, then DMG.

```bash
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
if [[ "${SIGN_MODE:-selfsigned}" != "developer-id" ]]; then echo "skip: notarization needs SIGN_MODE=developer-id"; exit 0; fi
PROFILE="${NOTARY_PROFILE:?set NOTARY_PROFILE}"
TARGET="${1:?app|dmg}"

if [[ "$TARGET" == "app" ]]; then
  ZIP="$ROOT_DIR/build/$APP_NAME-notarize-$(date +%Y%m%d-%H%M%S).zip"
  ditto -c -k --keepParent "$BUILT_APP" "$ZIP"
  xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait
  xcrun stapler staple "$BUILT_APP"
else
  DMG="$(ls -t "$ROOT_DIR"/build/"$APP_NAME"-*.dmg | head -1)"
  codesign --force --timestamp --sign "${SIGN_IDENTITY:?}" "$DMG"
  xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
  xcrun stapler staple "$DMG"
  spctl -a -t open --context context:primary-signature -vv "$DMG"
fi
```

On failure, print the log with `xcrun notarytool log <submission-id> --keychain-profile "$PROFILE"`.

**`scripts/package-dmg.sh`**: drag-to-Applications DMG; every output name is unique, nothing is overwritten.

```bash
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "$BUILT_APP/Contents/Info.plist")"
STAMP="$(date +%Y%m%d-%H%M%S)"
STAGING="$ROOT_DIR/build/dmg-staging-$STAMP"
DMG="$ROOT_DIR/build/$APP_NAME-$VERSION-arm64-$STAMP.dmg"

mkdir -p "$STAGING"
ditto "$BUILT_APP" "$STAGING/$APP_NAME.app"
ln -s /Applications "$STAGING/Applications"        # system location; see §7.1 exception
hdiutil create -volname "$APP_NAME $VERSION" -srcfolder "$STAGING" -fs HFS+ -format UDZO "$DMG"
echo "$DMG"   # the staging folder is left in place
```

**`scripts/install.sh`**: local install. It never removes, moves or overwrites an existing copy: if one is installed, it stops and tells the user what to do.

```bash
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
QUIT_TIMEOUT_S=10
SRC="${1:-$BUILT_APP}"
DEST="${INSTALL_DIR:-/Applications}/$APP_NAME.app"
[[ -d "$SRC" ]] || { echo "error: app not found: $SRC (run ./scripts/build.sh)" >&2; exit 1; }
codesign --verify --strict "$SRC"

if [[ -e "$DEST" ]]; then
  echo "error: $DEST already exists. Quit $APP_NAME, move the old copy away yourself (e.g. drag it to the Trash in Finder), then re-run." >&2
  exit 1
fi

is_running() { [[ "$(osascript -e "application id \"$BUNDLE_ID\" is running" 2>/dev/null)" == "true" ]]; }
if is_running; then
  osascript -e "quit app id \"$BUNDLE_ID\"" >/dev/null 2>&1 || true
  for _ in $(seq "$QUIT_TIMEOUT_S"); do is_running || break; sleep 1; done
  is_running && { echo "error: $APP_NAME did not quit within ${QUIT_TIMEOUT_S}s; quit it and re-run." >&2; exit 1; }
fi

ditto "$SRC" "$DEST"
open "$DEST"   # first run: onboarding (Screen Recording, launch at login)
```

**`scripts/check-offline.sh`**: fails the build if the offline promise or bundle hygiene breaks: any `URLSession`, `NWConnection`, `http://` or `https://` in `App/` or `Packages/Core/Sources/` outside an allowlist (the `x-apple.systempreferences:` deep link is not HTTP), any `network` key in the entitlements, any ATS key in Info.plist, any `.h` or `Credits.rtf` in the built bundle. Same `SCRIPT_DIR` header as above.

### 7.4 Signing paths and TCC

| Path | Use | Screen Recording grant |
|---|---|---|
| Ad-hoc (`SIGN_MODE=adhoc`) | Quick personal builds | **Reset on every rebuild** (new cdhash); re-grant in System Settings, or reset with `tccutil` |
| Self-signed (`SIGN_MODE=selfsigned`) | Personal daily use | Survives rebuilds: the designated requirement is tied to the certificate. Create once in Keychain Access › Certificate Assistant › Create a Certificate (type "Code Signing") |
| Developer ID (`SIGN_MODE=developer-id`) | Distribution | Stable; notarized and stapled, Gatekeeper-clean |

Typical flows:

```bash
SIGN_MODE=adhoc make build sign install
```

```bash
SIGN_MODE=selfsigned SIGN_IDENTITY="LightScreenShot Local Signing" make build sign install
```

```bash
SIGN_MODE=developer-id SIGN_IDENTITY="Developer ID Application: <Name> (<TEAMID>)" NOTARY_PROFILE=<profile> make dist
```

End users install by opening the DMG and dragging LightScreenShot onto Applications. Launch at login is set by the app's onboarding (§4.1), not by any script.

---

## 8. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| TCC grant tied to the code signature; ad-hoc builds get a new identity each time | Capture denied after every rebuild | Self-signed or Developer ID for daily use; `sign.sh` warns in ad-hoc mode; onboarding detects denial and deep-links; `tccutil reset` for clean retests |
| macOS 15+ periodic screen-capture re-confirmation (the persistent-capture entitlement is restricted) | A system prompt about monthly that cannot be suppressed | Accept and document. Do not switch to `SCContentSharingPicker` (breaks the instant frozen-frame flow). Treat SCK "declined" as onboarding, never a crash. Re-test on each major macOS |
| Permission granted but not effective until relaunch | Capture still fails | "Quit & Reopen" in onboarding; preflight before each capture |
| Overlay not above full-screen apps or causing a Space switch | Overlay missing on the active Space | `.screenSaver` level with `.canJoinAllSpaces` + `.fullScreenAuxiliary` + `.stationary`; configuration asserted in a unit test; manual smoke with full-screen Safari/Keynote, Stage Manager, Mission Control |
| Key events not delivered to a non-activating panel of an accessory app | Esc and shortcuts dead | `canBecomeKey = true`, first-responder view; verified in M1 on macOS 14 and 15; fallback `NSApp.activate()` before showing (D4); UI test on Esc |
| Multi-display: mixed scales, flipped coordinate systems, portrait, unplug mid-session | Wrong crop or misplaced overlay | One tested `CoordinateSpace`; scale derived from the captured image; cancel on screen-parameter change; one selection at a time (report §3.3) |
| Own windows or the colour panel in the capture | Artifacts in the screenshot | Capture before any overlay is shown; app excluded in `SCContentFilter` |
| Protected content / secure input renders black | Unexpected black areas | OS behaviour; documented |
| Cmd+Shift+9 taken by another app | Hotkey silently missing | Registration result checked; menu warning item and Preferences warning (§3.11) |
| Swift 6 strict concurrency friction with SCK and AppKit | Compile friction or races | Main-actor app, `Sendable` values, stateless `Sendable` provider, `@concurrent` export; one documented `ImageBox` at most |
| XCUITest flakiness on a full-screen overlay | Unreliable CI | Fake capture and permission, accessibility identifiers, `waitForExistence` (no sleeps), separate job, at most 1 retry |
| KeyboardShortcuts dependency changes or is abandoned | Build or behaviour break | Exact version pin; confined to two files; fallback is an own Carbon `RegisterEventHotKey` wrapper |
| Notarization failure (timestamp, runtime, nested code) | Release blocked | `sign.sh` enforces runtime and timestamp, never `--deep`; notary log printed |
| Network use creeping back in | Breaks the offline promise | No network entitlement (sandbox blocks sockets); `sign.sh` and `check-offline.sh` fail the build |
| Original-behaviour details that the report marks *(inferred)* (badge offsets, tools-bar rows 3–5) | Small visual mismatch | Marked **(verify)**; compared against the original before freezing M2/M3 |

---

## 9. Definition of done

- [ ] Milestones M0–M9 complete; every acceptance criterion verified on Apple silicon with macOS 14 and macOS 15 or later.
- [ ] Tests written before code per milestone; unit, integration and UI suites pass; line coverage ≥ 80% on the gate targets (Core ≥ 90%), reported by `xccov`.
- [ ] Every Keep / Keep-improved / Replace-local row of §2 implemented; every Remove row absent; none of NR-1…NR-16 reproducible.
- [ ] Binding decisions (§9 of the report) hold: no telemetry; no network entitlement or code (TLS 1.2+ rule documented for any future network use); Esc commits text; native pixels by default with "Save at 1x" = `1/scale`; PNG default with JPEG + quality; per-screen borderless overlay at screen-saver level on all Spaces and full-screen apps; no upload; text 24 pt default, size and colour adjustable from the toolbar.
- [ ] Binary arm64 only; hardened runtime and App Sandbox on; entitlements limited to sandbox, user-selected read-write, print.
- [ ] Self-signed build (stable local certificate) installs and runs; Screen Recording grant survives rebuilds. Ad-hoc and Developer ID paths documented as optional, with the TCC caveat.
- [ ] `./scripts/install.sh` or the DMG installs the app; first run shows onboarding, Screen Recording can be granted, launch at login registers, and the app returns after reboot.
- [ ] No original name, icons or artwork anywhere; name and bundle id set only in `Config/Base.xcconfig`; third-party notices ship.
- [ ] No absolute or machine-specific paths in committed files; every script resolves `SCRIPT_DIR`; every documented command is relative to the project root.
- [ ] Manual smoke checklist passed and recorded for the release.

---

## 10. Decisions (resolved 2026-12-13)

| # | Decision | Chosen |
|---|---|---|
| 1 | App name, bundle id, icon | **LightScreenShot**, bundle id `com.lex.lightscreenshot` (set only in `Config/Base.xcconfig`). Icon: original artwork, designed before M9. Note: the name is close to the original's; fine for personal use, re-check before any public distribution. |
| 2 | Signing | **Self-signed, personal use**: one stable local code-signing certificate (`SIGN_MODE=selfsigned`, the default) so the Screen Recording grant survives rebuilds. Ad-hoc and Developer ID remain optional script paths. |
| 3 | Share button | **Included, hidden by default** (`showShareButton = false`); enabled in Preferences. |
| 4 | Overlay key matching | **Physical key position (ANSI key codes), like the original** — independent of keyboard layout. |
| 5 | Persisted tool settings | **Only the colour** persists, like the original; line width (3) and text size (24 pt) reset each launch. |
| 6 | Launch at login in onboarding | **Always pre-checked**; a warning hint appears when not running from an Applications folder. |
