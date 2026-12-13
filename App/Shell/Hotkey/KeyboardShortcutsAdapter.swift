import AppKit
import Core
import KeyboardShortcuts

// The only Shell file that imports KeyboardShortcuts (plan D1); PreferencesView is the other.
// Thin adapter, excluded from the coverage gate (plan §6.4).

extension KeyboardShortcuts.Name {
    /// The capture hotkey, seeded with Cmd+Shift+9 only when the key was never written (C1).
    static let captureScreenshot = Self(
        PreferenceKeys.captureShortcutName, initial: KeyboardShortcutsBackend.DEFAULT_SHORTCUT)
}

/// `CaptureShortcutBackend` over the KeyboardShortcuts library (storage in `UserDefaults.standard`).
final class KeyboardShortcutsBackend: CaptureShortcutBackend {
    static let DEFAULT_SHORTCUT = KeyboardShortcuts.Shortcut(.nine, modifiers: [.command, .shift])
    /// The library's defaults-key prefix (plan §3.9, `PreferenceKeys.captureShortcut`).
    nonisolated private static let STORAGE_PREFIX = "KeyboardShortcuts_"

    let name: KeyboardShortcuts.Name

    init(name: KeyboardShortcuts.Name = .captureScreenshot) {
        self.name = name
    }

    /// A backend for another shortcut name with the same default seed (tests).
    convenience init(rawName: String) {
        self.init(name: KeyboardShortcuts.Name(rawName, initial: Self.DEFAULT_SHORTCUT))
    }

    /// The `UserDefaults` key the library uses for `rawName`.
    nonisolated static func storageKey(forRawName rawName: String) -> String {
        STORAGE_PREFIX + rawName
    }

    var current: RecordedShortcut? {
        KeyboardShortcuts.getShortcut(for: name).map(Self.recorded)
    }

    var isRegistered: Bool { KeyboardShortcuts.isEnabled(for: name) }

    func store(_ shortcut: RecordedShortcut?) {
        KeyboardShortcuts.setShortcut(shortcut.map(Self.libraryShortcut), for: name)
    }

    func listen(onPress: @escaping @MainActor () -> Void) {
        KeyboardShortcuts.onKeyDown(for: name) { onPress() }
    }

    func reassert() {
        KeyboardShortcuts.isEnabled = true
        KeyboardShortcuts.enable(name)
    }

    private static func recorded(_ shortcut: KeyboardShortcuts.Shortcut) -> RecordedShortcut {
        RecordedShortcut(
            keyCode: UInt16(truncatingIfNeeded: shortcut.carbonKeyCode),
            modifiers: KeyModifiers(shortcut.modifiers),
            keyEquivalent: shortcut.nsMenuItemKeyEquivalent,
            isTakenBySystem: shortcut.isTakenBySystem)
    }

    private static func libraryShortcut(_ shortcut: RecordedShortcut) -> KeyboardShortcuts.Shortcut {
        KeyboardShortcuts.Shortcut(
            KeyboardShortcuts.Key(rawValue: Int(shortcut.keyCode)), modifiers: shortcut.modifiers.eventModifierFlags)
    }
}
