import Core
import Foundation

// No-op stand-ins for the seams, used by `AppEnvironment.live` until each module lands and by
// tests that need a dependency to exist. Each logs so a stubbed path is visible in Console.

final class NoopCaptureRequester: CaptureRequesting {
    var isActive: Bool { false }

    func requestCapture(from trigger: CaptureTrigger) {
        Log.capture.info("capture requested (\(String(describing: trigger), privacy: .public)); stub coordinator")
    }
}

struct NoopExporter: ExportActionPerforming {
    func perform(_ action: ExportAction, request: ExportRequest) async throws(AppError) -> ExportOutcome {
        Log.export.info("export \(String(describing: action), privacy: .public) requested; stub exporter")
        return .cancelled
    }
}

final class NoopWindowPresenter: WindowPresenting {
    var isOnboardingVisible: Bool { false }
    func showPreferences() { Log.lifecycle.info("show preferences; stub presenter") }
    func showAbout() { Log.lifecycle.info("show about; stub presenter") }
    func showOnboarding() { Log.lifecycle.info("show onboarding; stub presenter") }
}

final class NoopHotkeyService: HotkeyService {
    var isRegistered: Bool { false }
    var shortcut: MenuShortcut? { nil }

    func start(onPress: @escaping @MainActor () -> Void, onChange: @escaping @MainActor () -> Void) {
        Log.hotkey.info("hotkey start; stub service registers nothing")
    }
}

final class NoopStatusItemController: StatusItemControlling {
    func install() { Log.lifecycle.info("status item install; stub controller") }
    func refresh() {}
    func uninstall() {}
}

/// A permission checker with a fixed answer (stub, and the `-UITestPermission` override).
nonisolated struct StubPermissionChecker: ScreenPermissionChecking {
    let isGranted: Bool

    func request() {}
}

/// A login item that is never registered.
nonisolated struct StubLaunchAtLogin: LaunchAtLoginControlling {
    var status: LaunchAtLoginStatus { .notRegistered }

    func setEnabled(_ enabled: Bool) throws {}
}
