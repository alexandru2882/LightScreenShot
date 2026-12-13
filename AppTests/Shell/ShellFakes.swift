import AppKit
import Core
import Foundation
import os
@testable import ScreenshotApp

// Fakes for the Shell module's own ports. Seam fakes shared with other modules live in
// AppTests/Support/SeamFakes.swift (integrator-owned).

/// In-memory capture shortcut storage with a controllable registration result.
final class FakeShortcutBackend: CaptureShortcutBackend {
    var current: RecordedShortcut?
    var registrationSucceeds = true
    private(set) var stored: [RecordedShortcut?] = []
    private(set) var listenCount = 0
    private(set) var reassertCount = 0
    private var onPress: (@MainActor () -> Void)?

    init(current: RecordedShortcut? = .cmdShift9) {
        self.current = current
    }

    var isRegistered: Bool { current != nil && listenCount > 0 && registrationSucceeds }

    func store(_ shortcut: RecordedShortcut?) {
        stored.append(shortcut)
        current = shortcut
    }

    func listen(onPress: @escaping @MainActor () -> Void) {
        listenCount += 1
        self.onPress = onPress
    }

    func reassert() { reassertCount += 1 }

    /// Simulates the user recording a new shortcut in the recorder (the library stores it first).
    func record(_ shortcut: RecordedShortcut?) { current = shortcut }

    func press() { onPress?() }
}

/// A `HotkeyService` + `CaptureShortcutEditing` fake for presenter and model tests.
final class FakeShortcutEditor: CaptureShortcutEditing {
    var isRegistered = true
    var shortcut: MenuShortcut? = RecordedShortcut.cmdShift9.menuShortcut
    var nextResult: ShortcutChangeResult = .accepted
    private(set) var startCount = 0
    private(set) var changeCount = 0
    private(set) var reassertCount = 0

    func start(onPress: @escaping @MainActor () -> Void, onChange: @escaping @MainActor () -> Void) {
        startCount += 1
    }

    func recorderDidChange() -> ShortcutChangeResult {
        changeCount += 1
        return nextResult
    }

    func reassert() { reassertCount += 1 }
}

/// Screen Recording permission with a switchable answer and a request counter.
nonisolated final class FakePermissionChecker: ScreenPermissionChecking {
    private struct State {
        var isGranted: Bool
        var requestCount = 0
        var grantsOnRequest = false
    }

    private let state: OSAllocatedUnfairLock<State>

    init(isGranted: Bool, grantsOnRequest: Bool = false) {
        state = OSAllocatedUnfairLock(initialState: State(isGranted: isGranted, grantsOnRequest: grantsOnRequest))
    }

    var isGranted: Bool {
        get { state.withLock { $0.isGranted } }
        set { state.withLock { $0.isGranted = newValue } }
    }

    var requestCount: Int { state.withLock { $0.requestCount } }

    func request() {
        state.withLock {
            $0.requestCount += 1
            if $0.grantsOnRequest { $0.isGranted = true }
        }
    }
}

/// A login item whose status the test controls; records every `setEnabled` call.
nonisolated final class FakeLaunchAtLogin: LaunchAtLoginControlling {
    struct Failure: Error {}

    private struct State {
        var status: LaunchAtLoginStatus
        var calls: [Bool] = []
        var statusAfterEnable: LaunchAtLoginStatus = .enabled
        var shouldFail = false
    }

    private let state: OSAllocatedUnfairLock<State>

    init(status: LaunchAtLoginStatus = .notRegistered) {
        state = OSAllocatedUnfairLock(initialState: State(status: status))
    }

    var status: LaunchAtLoginStatus {
        get { state.withLock { $0.status } }
        set { state.withLock { $0.status = newValue } }
    }

    var calls: [Bool] { state.withLock { $0.calls } }

    var statusAfterEnable: LaunchAtLoginStatus {
        get { state.withLock { $0.statusAfterEnable } }
        set { state.withLock { $0.statusAfterEnable = newValue } }
    }

    var shouldFail: Bool {
        get { state.withLock { $0.shouldFail } }
        set { state.withLock { $0.shouldFail = newValue } }
    }

    func setEnabled(_ enabled: Bool) throws {
        let fails = state.withLock { s -> Bool in
            s.calls.append(enabled)
            guard !s.shouldFail else { return true }
            s.status = enabled ? s.statusAfterEnable : .notRegistered
            return false
        }
        if fails { throw Failure() }
    }
}

final class RecordingSettingsOpener: SystemSettingsOpening {
    enum Pane: Equatable { case screenRecording, loginItems }
    private(set) var opened: [Pane] = []
    func openScreenRecordingSettings() { opened.append(.screenRecording) }
    func openLoginItemsSettings() { opened.append(.loginItems) }
}

final class RecordingTerminator: AppTerminating {
    private(set) var terminateCount = 0
    func terminate() { terminateCount += 1 }
}

final class RecordingActivator: AppActivating {
    private(set) var activateCount = 0
    func activate() { activateCount += 1 }
}

final class RecordingRelauncher: Relaunching {
    struct Failure: Error {}
    var shouldFail = false
    private(set) var relaunchCount = 0
    func relaunch() async throws {
        relaunchCount += 1
        if shouldFail { throw Failure() }
    }
}

final class RecordingMessageAlerter: MessageAlerting {
    private(set) var messages: [String] = []
    func showMessage(_ message: String, detail: String?) { messages.append(message) }
}

final class RecordingApplicationOpener: ApplicationOpening {
    struct Failure: Error {}
    var shouldFail = false
    private(set) var opened: [(url: URL, newInstance: Bool)] = []
    func openApplication(at url: URL, createsNewInstance: Bool) async throws {
        opened.append((url, createsNewInstance))
        if shouldFail { throw Failure() }
    }
}

/// Runs deferred work only when the test says so, to prove the deferral happens.
final class ManualDeferrer: Deferring {
    private var pending: [@MainActor () -> Void] = []
    var pendingCount: Int { pending.count }
    func perform(_ work: @escaping @MainActor () -> Void) { pending.append(work) }
    func runPending() {
        let work = pending
        pending = []
        work.forEach { $0() }
    }
}

extension RecordedShortcut {
    static let cmdShift9 = RecordedShortcut(
        keyCode: KeyCode.ANSI_9, modifiers: [.command, .shift], keyEquivalent: "9", isTakenBySystem: false)
}

/// An isolated `UserDefaults` suite with registered defaults.
enum TestDefaults {
    static func makeStore() -> PreferencesStore {
        let suite = "AppTests.Shell.\(UUID().uuidString)"
        let store = PreferencesStore(defaults: UserDefaults(suiteName: suite) ?? .standard)
        store.registerDefaults()
        return store
    }
}

extension NSMenu {
    /// The top-level item with an identifier (status menu items carry `StatusMenuBuilder.ID`s).
    func item(withIdentifier id: NSUserInterfaceItemIdentifier) -> NSMenuItem? {
        items.first { $0.identifier == id }
    }
}
