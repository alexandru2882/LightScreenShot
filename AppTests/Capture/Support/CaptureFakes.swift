import AppKit
import Core
import Foundation
@testable import ScreenshotApp

// Fakes for the Capture + Overlay module's own seams (OverlayPresenting, ScreenListing,
// ModalActivating, CursorSystem) and scriptable capture providers.

/// Two displays used by most coordinator tests: a 2× primary and a 1× secondary with a negative origin.
enum TestDisplays {
    static let primary = ScreenDescriptor(displayID: 1, frame: CGRect(x: 0, y: 0, width: 400, height: 300))
    static let secondary = ScreenDescriptor(displayID: 2, frame: CGRect(x: -320, y: 40, width: 320, height: 200))
    static let both = [primary, secondary]

    /// Far off every real screen, so real overlay panels in tests never cover the desktop.
    static let offscreenPrimary = ScreenDescriptor(
        displayID: 11, frame: CGRect(x: 100_000, y: 100_000, width: 400, height: 300))
    static let offscreenSecondary = ScreenDescriptor(
        displayID: 12, frame: CGRect(x: 101_000, y: 100_000, width: 320, height: 200))
    static let offscreenBoth = [offscreenPrimary, offscreenSecondary]
}

final class FakeScreenListing: ScreenListing {
    var screens: [ScreenDescriptor]
    init(_ screens: [ScreenDescriptor] = TestDisplays.both) { self.screens = screens }
    func currentScreens() -> [ScreenDescriptor] { screens }
}

final class FakeOverlayPresenter: OverlayPresenting {
    private(set) var shownStates: [EditorState] = []
    private(set) var updates: [EditorState] = []
    private(set) var shownOptions: [OverlayOptions] = []
    private(set) var closeCount = 0
    private(set) var isShowing = false
    var shareAnchor: CGRect?
    private var onAction: ((EditorAction) -> Void)?

    func show(_ state: EditorState, options: OverlayOptions, onAction: @escaping (EditorAction) -> Void) {
        shownStates.append(state)
        shownOptions.append(options)
        self.onAction = onAction
        isShowing = true
    }

    func update(_ state: EditorState) { updates.append(state) }

    func close() {
        closeCount += 1
        isShowing = false
    }

    /// Simulates user input reaching the coordinator.
    func send(_ action: EditorAction) { onAction?(action) }
}

final class RecordingActivation: ModalActivating {
    private(set) var events: [String] = []
    func activateForModal() { events.append("activate") }
    func restorePreviousApp() { events.append("restore") }
}

final class RecordingCursorSystem: CursorSystem {
    private(set) var hideCount = 0
    private(set) var unhideCount = 0
    private(set) var kinds: [CursorKind] = []
    private(set) var resetCount = 0
    var balance: Int { hideCount - unhideCount }
    func hide() { hideCount += 1 }
    func unhide() { unhideCount += 1 }
    func set(_ kind: CursorKind) { kinds.append(kind) }
    func reset() { resetCount += 1 }
}

/// Blocks every capture until `open()` is called.
actor CaptureGate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters = []
    }
}

/// Records every call, then delegates to `FakeCaptureProvider`, optionally after a gate.
actor CaptureCallLog {
    private(set) var calls: [[ScreenDescriptor]] = []
    func record(_ screens: [ScreenDescriptor]) { calls.append(screens) }
}

nonisolated struct ScriptedCaptureProvider: ScreenCaptureProviding {
    let log = CaptureCallLog()
    var gate: CaptureGate?
    var inner = FakeCaptureProvider()

    func captureAll(_ screens: [ScreenDescriptor]) async throws -> [CapturedDisplay] {
        await log.record(screens)
        if let gate { await gate.wait() }
        return try await inner.captureAll(screens)
    }
}

/// Records every overlay the coordinator creates and every beep.
@MainActor
final class SessionSpy {
    private(set) var overlays: [FakeOverlayPresenter] = []
    private(set) var controllers: [OverlayController] = []
    private(set) var beepCount = 0
    /// When set, real `OverlayController`s are made with this cursor system instead of fakes.
    var realCursor: RecordingCursorSystem?
    /// The colour panel bridge handed to real controllers.
    var colorPanel: ColorPanelBridge?

    func makeOverlay() -> any OverlayPresenting {
        if let realCursor {
            let controller = OverlayController(
                cursor: CursorController(system: realCursor),
                colorPanel: colorPanel ?? ColorPanelBridge(),
                requestKey: { _ in })
            controllers.append(controller)
            return controller
        }
        let overlay = FakeOverlayPresenter()
        overlays.append(overlay)
        return overlay
    }

    func beep() { beepCount += 1 }
}

/// A coordinator wired to fakes, plus handles on every fake.
@MainActor
final class CoordinatorHarness {
    let seams = SeamFakes()
    let screens: FakeScreenListing
    let activation = RecordingActivation()
    let notifications = NotificationCenter()
    let spy = SessionSpy()
    let coordinator: CaptureCoordinator

    init(
        provider: any ScreenCaptureProviding = FakeCaptureProvider(),
        permissionGranted: Bool = true,
        screens: [ScreenDescriptor] = TestDisplays.both,
        timeout: Duration = .seconds(CoreConstants.CAPTURE_TIMEOUT),
        realOverlayCursor: RecordingCursorSystem? = nil
    ) {
        let listing = FakeScreenListing(screens)
        self.screens = listing
        let spy = spy
        spy.realCursor = realOverlayCursor
        let environment = CaptureCoordinator.Environment(
            screens: listing,
            makeOverlay: { spy.makeOverlay() },
            activation: activation,
            notificationCenter: notifications,
            timeout: timeout,
            beep: { spy.beep() })
        coordinator = CaptureCoordinator(
            provider: provider,
            permission: StubPermissionChecker(isGranted: permissionGranted),
            windows: seams.windows,
            alerts: seams.alerts,
            exporter: seams.exporter,
            preferences: seams.preferences,
            environment: environment)
    }

    var madeOverlays: [FakeOverlayPresenter] { spy.overlays }
    var beepCount: Int { spy.beepCount }
    var lastOverlay: FakeOverlayPresenter? { spy.overlays.last }
    var lastController: OverlayController? { spy.controllers.last }

    /// A harness with real overlay panels on off-screen fake displays.
    static func withRealOverlays(cursor: RecordingCursorSystem = RecordingCursorSystem()) -> CoordinatorHarness {
        CoordinatorHarness(screens: TestDisplays.offscreenBoth, realOverlayCursor: cursor)
    }

    /// Starts a capture and waits until the overlay is up.
    func startEditing() async -> Bool {
        coordinator.requestCapture(from: .hotkey)
        return await waitUntil { self.coordinator.phase == .editing }
    }
}

/// Polls `condition` on the main actor until it holds or `timeout` passes.
@MainActor
func waitUntil(timeout: Duration = .seconds(3), _ condition: () -> Bool) async -> Bool {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while clock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return condition()
}
