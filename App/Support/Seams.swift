import AppKit
import Core

// Cross-module seams (plan §3.4, §6.2). See SEAMS.md at the project root for who owns what.
//
// Rules:
// - This file, AppEnvironment.swift, AppMain.swift and AppDelegate.swift are integrator-owned.
//   Module agents implement these protocols in their own folders and do not edit them.
// - Everything here is main-actor (the app target's default isolation, plan §3.7).
// - Core already defines the remaining ports: ScreenCaptureProviding, ScreenPermissionChecking,
//   LaunchAtLoginControlling, PasteboardWriting, Relaunching, Clock.

// MARK: - Shell → Capture

/// What started a capture request; used for logging and tests.
enum CaptureTrigger: Equatable, Sendable {
    case hotkey
    case menu
    case reopen
    case launchArgument
}

/// The capture session engine as the shell sees it (plan §3.5 step 1).
///
/// Owner: Capture (`CaptureCoordinator` in App/Capture). Callers: `AppDelegate` (hotkey, reopen,
/// `-UITestStartCapture`) and `StatusItemController` (menu, deferred one run-loop turn so the
/// menu has closed before the screen is captured).
protocol CaptureRequesting: AnyObject {
    /// True from the moment a capture is accepted until the session is back to idle.
    var isActive: Bool { get }
    /// Starts a session. Ignored unless idle (report §1.2); never throws, errors are presented
    /// by the coordinator (alerts after overlays close, onboarding for permission problems).
    func requestCapture(from trigger: CaptureTrigger)
}

// MARK: - Capture → Export

/// The user's action on a finished selection (plan §2.9, §4.9).
enum ExportAction: Equatable, Sendable {
    /// PNG + TIFF on the general pasteboard; no feedback on success.
    case copy
    /// `NSSavePanel`, then encode in the `imageFormat` preference.
    case save
    /// Print panel.
    case print
    /// Share picker. `anchor` is the Share button's frame in global Cocoa screen coordinates
    /// (bottom-left origin), captured before the overlays closed.
    case share(anchor: CGRect)
}

/// How an export ended when it did not fail.
enum ExportOutcome: Equatable, Sendable {
    case completed
    /// The user dismissed the Save, Print or Share panel. Not an error (plan §3.11).
    case cancelled
}

/// Performs one export action (plan §4.9). Owner: Export (App/Export).
///
/// The coordinator commits open text, builds the `ExportRequest` (annotations already filtered to
/// the selection's display), closes the overlays, then calls `perform`. The exporter flattens with
/// `ImageFlattener`, encodes with `ImageEncoder` (format and scale from `PreferencesStore` /
/// the request), and runs the action. On failure the coordinator presents the error.
protocol ExportActionPerforming {
    func perform(_ action: ExportAction, request: ExportRequest) async throws(AppError) -> ExportOutcome
}

// MARK: - Capture / AppDelegate → Shell

/// Opens the app's windows (plan §4.1). Owner: Shell (`WindowPresenter` in App/UI).
/// Each call brings an existing window forward instead of opening a second one, and activates
/// the app (`NSApp.activate()`) while it stays `.accessory`.
protocol WindowPresenting: AnyObject {
    func showPreferences()
    func showAbout()
    /// Screen Recording explanation, Grant Access, Quit & Reopen, launch at login (plan §3.10).
    func showOnboarding()
    /// True while the onboarding window is on screen; reopening the app then brings onboarding
    /// forward instead of capturing (A6).
    var isOnboardingVisible: Bool { get }
}

/// Shows an `AppError` to the user (plan §3.11). Real implementation: `AlertPresenter`.
/// Callers present only after the overlays are closed; permission problems go to onboarding.
protocol AlertPresenting: AnyObject {
    func present(_ error: AppError)
}

/// A shortcut as an `NSMenuItem` key equivalent (plan §4.1, report §2.3).
struct MenuShortcut: Equatable, Sendable {
    let keyEquivalent: String
    let modifiers: NSEvent.ModifierFlags
}

/// The global capture hotkey (plan D1). Owner: Shell (KeyboardShortcuts adapter in App/Shell;
/// KeyboardShortcuts may only be imported there and in `PreferencesView`).
protocol HotkeyService: AnyObject {
    /// Registers the capture shortcut and starts listening. `onPress` runs for every press;
    /// `onChange` runs whenever the shortcut or its registration state changes (menu rebuild).
    func start(onPress: @escaping @MainActor () -> Void, onChange: @escaping @MainActor () -> Void)
    /// False when no shortcut is set or the system refused it (menu warning item, plan §3.11).
    var isRegistered: Bool { get }
    /// The current shortcut for the menu item, nil when none.
    var shortcut: MenuShortcut? { get }
}

/// The menu bar item and its menu (plan §4.1). Owner: Shell (`StatusItemController`).
protocol StatusItemControlling: AnyObject {
    /// Adds the status item and builds the menu.
    func install()
    /// Rebuilds the menu after a hotkey or permission change.
    func refresh()
    /// Removes the status item (quit, A7).
    func uninstall()
}
