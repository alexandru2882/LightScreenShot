import AppKit
import Core

/// The capture hotkey service (plan D1, §3.11, C1–C8): registration state, menu shortcut and
/// recorder validation over a `CaptureShortcutBackend`.
///
/// The hotkey is never unregistered for Preferences (NR-1); the recorder pauses it only while recording.
final class HotkeyController: CaptureShortcutEditing {
    private let backend: any CaptureShortcutBackend
    private let mainMenu: () -> NSMenu?
    private let macOSMajorVersion: Int
    private var onChange: (@MainActor () -> Void)?
    /// The last value that passed validation; restored when a recording is rejected.
    private var lastAccepted: RecordedShortcut?

    init(
        backend: any CaptureShortcutBackend,
        mainMenu: @escaping () -> NSMenu? = { NSApp.mainMenu },
        macOSMajorVersion: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    ) {
        self.backend = backend
        self.mainMenu = mainMenu
        self.macOSMajorVersion = macOSMajorVersion
    }

    var isRegistered: Bool { backend.isRegistered }

    var shortcut: MenuShortcut? { backend.current?.menuShortcut }

    func start(onPress: @escaping @MainActor () -> Void, onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        lastAccepted = backend.current
        backend.listen(onPress: onPress)
        logRegistration()
    }

    func recorderDidChange() -> ShortcutChangeResult {
        guard let candidate = backend.current else {
            lastAccepted = nil
            Log.hotkey.info("capture shortcut cleared")
            onChange?()
            return .cleared
        }
        let conflict = candidate.menuShortcut.flatMap { MenuConflictFinder.item(matching: $0, in: mainMenu())?.title }
        let decision = ShortcutRules.evaluate(
            candidate, conflictingMenuItemTitle: conflict, macOSMajorVersion: macOSMajorVersion)
        switch decision {
        case .rejected(let rejection):
            Log.hotkey.info("recorded shortcut rejected: \(rejection.message, privacy: .public)")
            backend.store(lastAccepted)
            return .rejected(rejection.message)
        case .accepted:
            lastAccepted = candidate
            logRegistration()
            onChange?()
            return backend.isRegistered ? .accepted : .unavailable
        }
    }

    func reassert() {
        backend.reassert()
        logRegistration()
        onChange?()
    }

    private func logRegistration() {
        if backend.current != nil && !backend.isRegistered {
            Log.hotkey.error("capture shortcut could not be registered")
        }
    }
}
