import AppKit
import Core
import Foundation
@testable import ScreenshotApp

// Recording fakes for the seams in App/Support/Seams.swift, shared by all test suites.
// Owned by the integrator: modules add their own fakes in their own test folders.

final class RecordingCaptureRequester: CaptureRequesting {
    private(set) var requests: [CaptureTrigger] = []
    var isActive = false
    func requestCapture(from trigger: CaptureTrigger) { requests.append(trigger) }
}

final class RecordingHotkeyService: HotkeyService {
    private(set) var startCount = 0
    private var onPress: (@MainActor () -> Void)?
    private var onChange: (@MainActor () -> Void)?
    var isRegistered = true
    var shortcut: MenuShortcut? = nil

    func start(onPress: @escaping @MainActor () -> Void, onChange: @escaping @MainActor () -> Void) {
        startCount += 1
        self.onPress = onPress
        self.onChange = onChange
    }

    func press() { onPress?() }
    func change() { onChange?() }
}

final class RecordingStatusItem: StatusItemControlling {
    private(set) var installCount = 0
    private(set) var refreshCount = 0
    private(set) var uninstallCount = 0
    func install() { installCount += 1 }
    func refresh() { refreshCount += 1 }
    func uninstall() { uninstallCount += 1 }
}

final class RecordingWindowPresenter: WindowPresenting {
    enum Window: Equatable { case preferences, about, onboarding }
    private(set) var shown: [Window] = []
    var isOnboardingVisible = false
    func showPreferences() { shown.append(.preferences) }
    func showAbout() { shown.append(.about) }
    func showOnboarding() { shown.append(.onboarding) }
}

final class RecordingAlertPresenter: AlertPresenting {
    private(set) var presented: [String] = []
    func present(_ error: AppError) { presented.append(error.caseName) }
}

final class RecordingExporter: ExportActionPerforming {
    private(set) var actions: [ExportAction] = []
    var result: Result<ExportOutcome, AppError> = .success(.completed)
    func perform(_ action: ExportAction, request: ExportRequest) async throws(AppError) -> ExportOutcome {
        actions.append(action)
        return try result.get()
    }
}

/// One set of fakes plus an isolated `UserDefaults`, assembled into an `AppEnvironment`.
final class SeamFakes {
    let capture = RecordingCaptureRequester()
    let hotkey = RecordingHotkeyService()
    let statusItem = RecordingStatusItem()
    let windows = RecordingWindowPresenter()
    let alerts = RecordingAlertPresenter()
    let exporter = RecordingExporter()
    let preferences: PreferencesStore
    private let permissionGranted: Bool

    init(permissionGranted: Bool = true) {
        self.permissionGranted = permissionGranted
        let suite = "AppTests.\(UUID().uuidString)"
        preferences = PreferencesStore(defaults: UserDefaults(suiteName: suite) ?? .standard)
        preferences.registerDefaults()
        preferences.hasCompletedOnboarding = true
    }

    func environment(options: LaunchOptions = .standard) -> AppEnvironment {
        AppEnvironment(
            options: options,
            preferences: preferences,
            permission: StubPermissionChecker(isGranted: permissionGranted),
            launchAtLogin: StubLaunchAtLogin(),
            hotkey: hotkey,
            windows: windows,
            alerts: alerts,
            exporter: exporter,
            capture: capture,
            statusItem: statusItem)
    }
}
