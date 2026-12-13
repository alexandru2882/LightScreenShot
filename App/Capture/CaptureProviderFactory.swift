import Core
import Foundation

/// Chooses the capture provider for this launch: `FakeCaptureProvider` under `-UITestFakeCapture`
/// (Debug only, plan §6.3), otherwise ScreenCaptureKit.
enum CaptureProviderFactory {
    static func provider(options: LaunchOptions, bundleID: String = Bundle.main.bundleIdentifier ?? "") -> any ScreenCaptureProviding {
        #if DEBUG
        if options.useFakeCapture { return FakeCaptureProvider() }
        #endif
        return LiveCaptureProvider(bundleID: bundleID)
    }
}

extension CaptureCoordinator {
    /// The production coordinator for `AppEnvironment.live` (see SEAMS.md, slot `capture`).
    static func live(
        options: LaunchOptions,
        permission: any ScreenPermissionChecking,
        windows: any WindowPresenting,
        alerts: any AlertPresenting,
        exporter: any ExportActionPerforming,
        preferences: PreferencesStore
    ) -> CaptureCoordinator {
        CaptureCoordinator(
            provider: CaptureProviderFactory.provider(options: options),
            permission: permission, windows: windows, alerts: alerts,
            exporter: exporter, preferences: preferences, environment: .live())
    }
}
