import Core
import Foundation

/// Composition root: every service the app runs with, built once at launch (plan §3.4).
///
/// Integrator-owned. `live(options:)` wires each module's real type into its seam (see SEAMS.md);
/// tests build the same struct from fakes (`SeamFakes.environment(options:)`).
struct AppEnvironment {
    /// `UserDefaults` suite used under `-UITestResetDefaults` (plan §6.3).
    static let UI_TEST_DEFAULTS_SUITE = (Bundle.main.bundleIdentifier ?? "app") + ".uitests"

    let options: LaunchOptions
    let preferences: PreferencesStore
    let permission: any ScreenPermissionChecking
    let launchAtLogin: any LaunchAtLoginControlling
    let hotkey: any HotkeyService
    let windows: any WindowPresenting
    let alerts: any AlertPresenting
    let exporter: any ExportActionPerforming
    let capture: any CaptureRequesting
    let statusItem: any StatusItemControlling

    /// The production graph. Construction order follows the dependencies:
    /// preferences → permission, launch at login, hotkey → windows, alerts → exporter → capture → status item.
    /// One instance of each collaborator is shared by every module that uses it.
    static func live(options: LaunchOptions) -> AppEnvironment {
        let preferences = PreferencesStore(defaults: makeDefaults(options: options))
        let permission = makePermission(options: options)
        let launchAtLogin = makeLaunchAtLogin(options: options)
        // WindowPresenter needs the narrower editing protocol; the same controller is the HotkeyService.
        let hotkey = HotkeyController(backend: KeyboardShortcutsBackend())
        let windows = WindowPresenter(
            preferences: preferences, permission: permission, launchAtLogin: launchAtLogin, hotkey: hotkey)
        let alerts = AlertPresenter()
        let exporter = ExportService(preferences: preferences, clock: SystemClock(), pasteboard: SystemPasteboardWriter())
        let capture = CaptureCoordinator.live(
            options: options, permission: permission, windows: windows, alerts: alerts,
            exporter: exporter, preferences: preferences)
        return AppEnvironment(
            options: options,
            preferences: preferences,
            permission: permission,
            launchAtLogin: launchAtLogin,
            hotkey: hotkey,
            windows: windows,
            alerts: alerts,
            exporter: exporter,
            capture: capture,
            statusItem: StatusItemController(capture: capture, hotkey: hotkey, windows: windows, permission: permission))
    }

    /// Standard defaults, or an emptied test suite under `-UITestResetDefaults`.
    static func makeDefaults(options: LaunchOptions) -> UserDefaults {
        guard options.resetDefaults, let suite = UserDefaults(suiteName: UI_TEST_DEFAULTS_SUITE) else {
            return .standard
        }
        suite.removePersistentDomain(forName: UI_TEST_DEFAULTS_SUITE)
        return suite
    }

    /// A never-registered stub under `-UITestStubLoginItem` (Debug only), else `SMAppService`.
    private static func makeLaunchAtLogin(options: LaunchOptions) -> any LaunchAtLoginControlling {
        options.stubLoginItem ? StubLaunchAtLogin() : LaunchAtLoginService()
    }

    /// The `-UITestPermission` override (Debug only, see `LaunchOptions`), else the real
    /// CoreGraphics preflight check.
    private static func makePermission(options: LaunchOptions) -> any ScreenPermissionChecking {
        guard let override = options.permissionOverride else { return PermissionService() }
        return StubPermissionChecker(isGranted: override == .granted)
    }
}
