# Module seams and ownership

The app is built by four modules working in parallel plus one integrator. This file says who owns
which files, and which protocols connect the modules. The protocols live in
`App/Support/Seams.swift`; Core (`Packages/Core`) provides the remaining ports and all pure logic.
The authoritative design is `ImplementationPlan.md` (§3 architecture, §4 detailed design, §6 testing).

## Project facts every module relies on

- `LightScreenShot.xcodeproj` uses **file-system synchronized groups** for `App/`, `AppTests/` and
  `AppUITests/`. Add, move or rename files on disk; **never edit `project.pbxproj`** to add sources.
  Every file under `App/` becomes part of the app target (Swift is compiled, everything else is
  copied as a resource), except `Info.plist` and the `.gitkeep` placeholders, which are excluded by
  the exception set. A non-Swift file that must not ship needs an exception: ask the integrator.
- App module name is **`ScreenshotApp`** (independent of the product name): tests use
  `@testable import ScreenshotApp` and `import Core`.
- Swift 6 language mode, `SWIFT_STRICT_CONCURRENCY = complete`,
  `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and approachable concurrency for the app **and**
  `AppTests`. Mark pure value types `nonisolated` when they must conform to Core's `Sendable`
  protocols (see `StubPermissionChecker`). `AppUITests` uses nonisolated XCTest; mark UI tests `@MainActor`.
- Unit and integration tests: **Swift Testing** in `AppTests` (hosted by the app). XCTest only in
  `AppUITests` and for `measure` performance tests.
- When the app hosts unit tests (`LaunchOptions.isHostedByUnitTests`), `AppDelegate` starts no
  services; tests build what they need from fakes.
- Debug-only launch arguments (plan §6.3) are parsed by `LaunchOptions`:
  `-UITestFakeCapture`, `-UITestPermission granted|denied`, `-UITestResetDefaults`, `-UITestStartCapture`,
  `-UITestStubLoginItem` (never-registered login item, so UI runs leave no login item behind).
- Errors: every module reports failures as `AppError` (`App/Support/AppError.swift`, plan §3.11),
  with `AppError(CaptureError)`, `AppError(FlattenError)`, `AppError(EncodeError)` and
  `AppError.wrapping(_:fallback:)` for mapping. Log with `Log.capture`, `Log.export`, `Log.hotkey`,
  `Log.lifecycle` (`App/Support/Log.swift`).
- Shared recording fakes for every seam: `AppTests/Support/SeamFakes.swift` (`SeamFakes` builds a
  whole `AppEnvironment`). Reuse them; put module-specific fakes in your own test folder.
- KeyboardShortcuts 3.1.0 is linked into the app (exact pin). Import it only in the Shell's hotkey
  adapter and `PreferencesView` (plan D1).
- No network code, no URLs in Swift sources (`./scripts/check-offline.sh` fails the build).

## Ownership

| Module | Owns (create and edit freely) | Must not edit |
|---|---|---|
| **Integrator** | `App/AppMain.swift`, `App/AppDelegate.swift`, `App/Support/**`, `AppTests/Support/**`, `AppTests/SmokeTests.swift`, `LightScreenShot.xcodeproj/**`, `Config/**`, `SEAMS.md` | — |
| **Shell** | `App/Shell/**`, `App/UI/**`, `AppTests/Shell/**` | everything else |
| **Capture + Overlay** | `App/Capture/**`, `App/Overlay/**`, `AppTests/Capture/**`, `AppTests/Overlay/**`, `AppUITests/**` | everything else |
| **Export** | `App/Export/**`, `AppTests/Export/**` | everything else |
| **Packaging** | `scripts/**` except `config.sh`, `build.sh`, `test.sh`, `check-offline.sh`, `test-core.sh` (extend those only by adding, keeping their behaviour); `Makefile`, `LICENSES/**`, `README.md`, `Tests/MANUAL_SMOKE.md`, `App/Assets.xcassets/**` (app icon) | everything else |

`Packages/Core` is done and tested. Change it only when truly required, with tests, and report it.

**Wiring is integrator-only.** No module edits `AppDelegate`, `AppMain`, `AppEnvironment` or
`Seams.swift`. If a seam is missing something, add a narrower protocol or extension in your own
folder, and list the requested seam change in your report; the integrator applies it.

## Seams

All protocols are main-actor. Core ports are `Sendable` value-level protocols.

### Shell → Capture: `CaptureRequesting` (implemented by Capture)

```swift
protocol CaptureRequesting: AnyObject {
    var isActive: Bool { get }
    func requestCapture(from trigger: CaptureTrigger)   // .hotkey, .menu, .reopen, .launchArgument
}
```

Ignored unless idle. Never throws: the coordinator presents errors itself (alert after overlays
close, onboarding for permission problems). The Shell defers menu-triggered requests one run-loop
turn so the menu has closed before capture.

### Capture → Export: `ExportActionPerforming` (implemented by Export)

```swift
enum ExportAction { case copy, save, print, share(anchor: CGRect) }   // anchor: global Cocoa screen coords
enum ExportOutcome { case completed, cancelled }                       // cancelled panel is not an error
protocol ExportActionPerforming {
    func perform(_ action: ExportAction, request: ExportRequest) async throws(AppError) -> ExportOutcome
}
```

The coordinator commits open text, builds the Core `ExportRequest` (annotations filtered to the
selection's display, `outputScale` from preferences), closes the overlays, calls `perform`, and
presents a thrown `AppError` via `AlertPresenting`. The exporter flattens (`ImageFlattener`),
encodes (`ImageEncoder`; Save/Share format from `PreferencesStore.exportFormat`, Copy always PNG +
TIFF), names files with `FileNamer` + `Clock`, and writes through `PasteboardWriting` for Copy.

### Capture / AppDelegate → Shell (implemented by Shell)

```swift
protocol WindowPresenting: AnyObject { func showPreferences(); func showAbout(); func showOnboarding() }
protocol HotkeyService: AnyObject {
    func start(onPress: @escaping @MainActor () -> Void, onChange: @escaping @MainActor () -> Void)
    var isRegistered: Bool { get }
    var shortcut: MenuShortcut? { get }       // keyEquivalent + modifiers for the menu item
}
protocol StatusItemControlling: AnyObject { func install(); func refresh(); func uninstall() }
```

Core ports the Shell implements: `ScreenPermissionChecking` (`PermissionService`),
`LaunchAtLoginControlling` (`LaunchAtLoginService` over `SMAppService.mainApp`), `Relaunching`.

### Errors: `AlertPresenting` (implemented by the integrator: `AlertPresenter`)

```swift
protocol AlertPresenting: AnyObject { func present(_ error: AppError) }
```

## Composition root

`AppEnvironment.live(options:)` (`App/Support/AppEnvironment.swift`) builds the graph in this order:
preferences → permission, launch at login, hotkey → windows, alerts → exporter → capture → status item.
Today every module slot holds a no-op stub from `App/Support/Stubs.swift`. Each module provides a
real type with an initializer that takes only already-built dependencies; the integrator swaps it in:

| Slot | Real type (module) | Expected initializer dependencies |
|---|---|---|
| `permission` | `PermissionService` (Shell) | none (kept behind the `-UITestPermission` override) |
| `launchAtLogin` | `LaunchAtLoginService` (Shell) | none |
| `hotkey` | KeyboardShortcuts adapter (Shell) | none |
| `windows` | `WindowPresenter` (Shell) | preferences, permission, launchAtLogin, hotkey |
| `exporter` | export service composing Clipboard/File/Print/Share exporters (Export) | preferences, clock, pasteboard writer |
| `capture` | `CaptureCoordinator` (Capture) | capture provider (`LiveCaptureProvider`, or `FakeCaptureProvider` under `-UITestFakeCapture`), permission, windows, alerts, exporter, preferences |
| `statusItem` | `StatusItemController` (Shell) | capture, hotkey, windows, permission |

`AppDelegate` then: registers preference defaults, installs the status item, starts the hotkey
(press → `requestCapture(from: .hotkey)`, change → `statusItem.refresh()`), shows onboarding on
first run or when Screen Recording is missing, handles `-UITestStartCapture`, routes app reopen to
`requestCapture(from: .reopen)`, and uninstalls the status item on terminate.

## Commands (from the project root)

```bash
./scripts/test.sh
```

```bash
./scripts/test.sh --ui
```

```bash
./scripts/build.sh
```

```bash
./scripts/check-offline.sh
```

Build artifacts go to `build/` (gitignored). For ad-hoc xcodebuild runs, pass
`-derivedDataPath build/DerivedData`. UI tests need Accessibility / automation approval and cannot
run unattended; `test.sh` skips them unless `--ui` is given.
