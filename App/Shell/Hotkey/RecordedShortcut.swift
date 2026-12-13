import AppKit
import Core

/// A capture shortcut as the Shell sees it, independent of the KeyboardShortcuts library.
nonisolated struct RecordedShortcut: Equatable, Sendable {
    /// Physical key code (`kVK_*`, see Core `KeyCode`).
    let keyCode: UInt16
    let modifiers: KeyModifiers
    /// The `NSMenuItem` key equivalent for the current layout; nil when the key has none (e.g. F-keys).
    let keyEquivalent: String?
    /// The library's check against enabled system-wide shortcuts (Spotlight, Mission Control, ...).
    let isTakenBySystem: Bool

    /// The menu item form, nil when the key cannot be shown as a key equivalent.
    var menuShortcut: MenuShortcut? {
        guard let keyEquivalent, !keyEquivalent.isEmpty else { return nil }
        return MenuShortcut(keyEquivalent: keyEquivalent, modifiers: modifiers.eventModifierFlags)
    }
}

nonisolated extension KeyModifiers {
    private static let PAIRS: [(KeyModifiers, NSEvent.ModifierFlags)] = [
        (.command, .command), (.shift, .shift), (.option, .option), (.control, .control), (.function, .function),
    ]

    /// Maps AppKit modifier flags; flags without a Core counterpart (Caps Lock) are dropped.
    init(_ flags: NSEvent.ModifierFlags) {
        self = Self.PAIRS.reduce(into: KeyModifiers()) { result, pair in
            if flags.contains(pair.1) { result.insert(pair.0) }
        }
    }

    var eventModifierFlags: NSEvent.ModifierFlags {
        Self.PAIRS.reduce(into: NSEvent.ModifierFlags()) { result, pair in
            if contains(pair.0) { result.insert(pair.1) }
        }
    }
}

nonisolated extension MenuShortcut {
    /// Standard macOS symbol order: Control, Option, Shift, Command.
    private static let SYMBOLS: [(NSEvent.ModifierFlags, String)] = [
        (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
    ]

    /// Human-readable form, e.g. "⇧⌘9".
    var displayString: String {
        let prefix = Self.SYMBOLS.filter { modifiers.contains($0.0) }.map(\.1).joined()
        return prefix + keyEquivalent.uppercased()
    }
}
