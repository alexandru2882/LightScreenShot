import AppKit
import Core

/// Bridge between Core's `KeyModifiers` and AppKit's modifier flags, shared by the Shell
/// (hotkey recorder, menu key equivalents) and the Overlay (key routing). Integrator-owned.
nonisolated extension KeyModifiers {
    private static let APPKIT_PAIRS: [(KeyModifiers, NSEvent.ModifierFlags)] = [
        (.command, .command), (.shift, .shift), (.option, .option), (.control, .control), (.function, .function),
    ]

    /// Maps AppKit modifier flags; flags without a Core counterpart (Caps Lock) are dropped.
    init(_ flags: NSEvent.ModifierFlags) {
        self = Self.APPKIT_PAIRS.reduce(into: KeyModifiers()) { result, pair in
            if flags.contains(pair.1) { result.insert(pair.0) }
        }
    }

    /// The AppKit flags for these modifiers.
    var eventModifierFlags: NSEvent.ModifierFlags {
        Self.APPKIT_PAIRS.reduce(into: NSEvent.ModifierFlags()) { result, pair in
            if contains(pair.0) { result.insert(pair.1) }
        }
    }
}
