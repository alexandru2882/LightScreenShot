import Core
import Foundation

/// Composition root: every service the app runs with, built once at launch (plan §3.4).
///
/// Integrator-owned. `live(options:)` is where each module's real type replaces its stub;
/// module agents expose an initializer (see SEAMS.md) and the integrator wires it here.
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
    static func live(options: LaunchOptions) -> AppEnvironment {
        let preferences = PreferencesStore(defaults: makeDefaults(options: options))
        let permission = makePermission(options: options)
        // Stubs until the Shell, Capture and Export modules land (see SEAMS.md).
        return AppEnvironment(
            options: options,
            preferences: preferences,
            permission: permission,
            launchAtLogin: StubLaunchAtLogin(),
            hotkey: NoopHotkeyService(),
            windows: NoopWindowPresenter(),
            alerts: AlertPresenter(),
            exporter: NoopExporter(),
            capture: NoopCaptureRequester(),
            statusItem: NoopStatusItemController())
    }

    /// Standard defaults, or an emptied test suite under `-UITestResetDefaults`.
    static func makeDefaults(options: LaunchOptions) -> UserDefaults {
        guard options.resetDefaults, let suite = UserDefaults(suiteName: UI_TEST_DEFAULTS_SUITE) else {
            return .standard
        }
        suite.removePersistentDomain(forName: UI_TEST_DEFAULTS_SUITE)
        return suite
    }

    /// The `-UITestPermission` override, else the real check (stubbed as granted until Shell lands).
    private static func makePermission(options: LaunchOptions) -> any ScreenPermissionChecking {
        guard let override = options.permissionOverride else { return StubPermissionChecker(isGranted: true) }
        return StubPermissionChecker(isGranted: override == .granted)
    }
}
