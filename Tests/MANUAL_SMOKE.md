# Manual smoke test (per release)

Covers what automated tests cannot: real ScreenCaptureKit capture, real displays, the real global
hotkey, TCC prompts, launch at login and the installed, signed bundle (plan §6.1). Run it on Apple
silicon with macOS 14 and with macOS 15 or later. All commands run from the project root.

Copy the record block, fill it in, and keep it with the release notes.

```text
Version / build:            (About window)
Commit:                     (git rev-parse --short HEAD)
Signing mode:               adhoc | selfsigned | developer-id
macOS version(s):
Mac model / displays:       (e.g. MacBook Pro built-in Retina + 1x external)
Tester / date:
Result:                     PASS | FAIL (list failed item numbers)
```

## 0. Build, sign, install

- [ ] 0.1 Build, sign and package:

  ```bash
  make build sign dmg
  ```

- [ ] 0.2 Signature and architecture of the built app are as expected (adhoc,runtime or the
  certificate; arm64 only; entitlements only sandbox, user-selected read-write, print):

  ```bash
  codesign -dv --entitlements - build/LightScreenShot.xcarchive/Products/Applications/LightScreenShot.app
  ```

  ```bash
  lipo -archs build/LightScreenShot.xcarchive/Products/Applications/LightScreenShot.app/Contents/MacOS/LightScreenShot
  ```

- [ ] 0.3 Open the newest DMG in `build/`: it shows the app and an **Applications** shortcut; the
  volume name has the version.
- [ ] 0.4 Install by dragging from the DMG, or with `./scripts/install.sh`. When a previous copy
  exists, `install.sh` prints the path it replaces and where the old copy went (Trash).
- [ ] 0.5 Installed app verifies:

  ```bash
  codesign --verify --deep --strict --verbose=2 /Applications/LightScreenShot.app
  ```

- [ ] 0.6 No stray files in the bundle (`.h`, `Credits.rtf`) and the offline check passes:

  ```bash
  ./scripts/check-offline.sh /Applications/LightScreenShot.app
  ```

## 1. First run and permissions

- [ ] 1.1 Clean state: reset the grant, then launch the installed app.

  ```bash
  ./scripts/reset-tcc.sh
  ```

- [ ] 1.2 No Dock icon; status item shows in the menu bar with an SF Symbol icon.
- [ ] 1.3 Onboarding appears: explains Screen Recording, shows the current hotkey, has the
  pre-checked "Start at login" checkbox, and mentions the macOS 15+ periodic prompt.
- [ ] 1.4 Running from outside an Applications folder (e.g. the mounted DMG) shows the
  launch-at-login warning hint.
- [ ] 1.5 **Grant Access** shows the system prompt (first time) and opens System Settings at
  Privacy & Security › Screen Recording.
- [ ] 1.6 Status menu shows **Grant Screen Recording Access…** while not granted; a capture
  attempt routes to onboarding instead of failing silently.
- [ ] 1.7 After granting, **Quit & Reopen** relaunches the app; capture now works and the grant
  item is gone from the menu.
- [ ] 1.8 Self-signed only: rebuild, re-sign with the same certificate, reinstall; capture still
  works without a new prompt.
- [ ] 1.9 Ad-hoc only: after a rebuild + reinstall macOS asks again (expected; README explains).
- [ ] 1.10 macOS 15+: the periodic re-confirmation prompt, when it appears, does not crash the
  app; choosing Allow keeps capture working; declining routes to onboarding.

## 2. Hotkey and menu

- [ ] 2.1 Cmd+Shift+9 starts a capture from any app, including a full-screen app.
- [ ] 2.2 Status menu "Take screenshot" shows the current hotkey; the menu is not in the frozen
  image.
- [ ] 2.3 Change the hotkey in Preferences; the new one works at once, the old one does nothing,
  and the menu caption updates.
- [ ] 2.4 Cmd+Shift+3/4/5 is rejected with an inline message; a shortcut taken by another app
  shows the warning item in the menu and in Preferences.
- [ ] 2.5 Clear the shortcut; relaunch; it stays cleared; capture from the menu still works.
- [ ] 2.6 Opening the app again from Finder or Launchpad while it runs starts a capture.
- [ ] 2.7 The hotkey is ignored while a capture is already running.

## 3. Capture and overlay

- [ ] 3.1 One display, Retina: overlay covers the screen, frozen image is sharp and dimmed;
  the menu bar and own status icon look as before the capture.
- [ ] 3.2 Two displays (Retina + 1x external): both get an overlay; the screen under the mouse
  takes keys; a selection never spans screens.
- [ ] 3.3 Own windows (Preferences, About, onboarding) are not in the captured image.
- [ ] 3.4 Full-screen Space (Safari or Keynote full screen): overlay appears on that Space
  without a Space switch.
- [ ] 3.5 Stage Manager on, Mission Control: overlay still above everything.
- [ ] 3.6 Drag to select; size badge shows output pixels and stays on screen; handles resize;
  drag inside moves; double-click toggles full-screen selection; click outside starts anew.
- [ ] 3.7 Arrows move by 1 pt (2 pt on auto-repeat); Shift+arrows resize; Cmd+A / Cmd+F toggle
  full-screen selection.
- [ ] 3.8 Unplug or rearrange a display during a session: the session cancels cleanly.
- [ ] 3.9 Esc with no tool active cancels; the cursor is visible afterwards.
- [ ] 3.10 Protected content (e.g. a DRM video) renders black: expected OS behaviour.

## 4. Tools

- [ ] 4.1 Pencil, line, arrow, ellipse, rectangle, marker each draw with the current colour and
  width; drawing outside the selection is cropped from the export.
- [ ] 4.2 Width: scroll wheel, Cmd+= / Cmd+-, and Cmd+keypad +/- change it (3 to 50).
- [ ] 4.3 Colour swatch opens the colour panel above the overlay; the colour persists across
  relaunches; width and text size do not.
- [ ] 4.4 Text: 24 pt default; Return and Tab are literal; size via scroll and the toolbar
  control (10 to 250); Esc **commits** the text; clicking an existing text reopens it.
- [ ] 4.5 Undo (Cmd+Z and the button) and redo (Cmd+Shift+Z); the undo button is disabled when
  there is nothing to undo.
- [ ] 4.6 Clicking the active tool deselects it; Esc with a tool active deselects the tool only.
- [ ] 4.7 Toolbar buttons fire only when press and release are on the same button.

## 5. Actions and export

- [ ] 5.1 Copy (Cmd+C and button): pastes as an image in Preview (File › New from Clipboard) and
  in a TextEdit rich-text document.
- [ ] 5.2 Save (Cmd+S): panel proposes "Screenshot at <date>.png", remembers the folder, can
  create folders; the file opens and matches the selection at native pixels.
- [ ] 5.3 Preferences "Save at 1x": saved file is downscaled by the screen scale.
- [ ] 5.4 Preferences JPEG with a lower quality: saved file is `.jpg` and smaller; Copy still
  puts PNG + TIFF on the pasteboard.
- [ ] 5.5 Save to a folder without write access: an alert explains the error.
- [ ] 5.6 Print (Cmd+P): print panel opens with the image fitted and centred; Save as PDF works.
- [ ] 5.7 Share (enable "Show Share button" first): picker opens next to the button; AirDrop,
  Mail or Notes receive the image. Hidden again when the preference is off.
- [ ] 5.8 Close (Cmd+X and button) discards the capture; the overlay is gone before every action
  dialog appears.
- [ ] 5.9 Cmd+D and Cmd+E beep (removed cloud actions); Cmd+S/C/P beep with no selection.

## 6. Preferences, About, launch at login

- [ ] 6.1 Preferences opens in front, the app keeps no Dock icon, and the hotkey still works
  while it is open. Cmd+W closes it; Cmd+C/V work in text fields.
- [ ] 6.2 About: name, copyright, version and build match the bundle; KeyboardShortcuts MIT notice;
  "No data leaves this Mac"; no web links.
- [ ] 6.3 Launch at login: enable it, log out and in (or reboot); the app is back in the menu bar.
  Disabling it in System Settings › General › Login Items is reflected in Preferences.
- [ ] 6.4 Quit from the menu removes the status item at once.

## 7. Offline

- [ ] 7.1 With Little Snitch / LuLu (or `nettop -p LightScreenShot`) watching, a full session
  (capture, annotate, copy, save, print) makes no network connection.
