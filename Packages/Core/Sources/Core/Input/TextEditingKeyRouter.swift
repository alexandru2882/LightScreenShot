/// Where a key event goes while the overlay is active.
public enum KeyRoute: Equatable, Sendable {
    /// Let the text editor (first responder) handle the key.
    case textEditor
    /// Handle in the overlay. `command` is `nil` for unbound keys. When `commitTextFirst`
    /// is true the open text box must be committed before the command runs.
    case overlay(OverlayCommand?, commitTextFirst: Bool)
}

/// Routes keys between the open text box and the overlay (plan §4.5).
///
/// While a text box is open:
/// - Cmd+C / X / V / A and Cmd+Z / Cmd+Shift+Z (no Option/Control) → `.textEditor`.
/// - Esc → overlay `.escape`, committing the text first (plan §9 #4).
/// - Any other mapped Cmd shortcut (Save, Print, Close, full screen, width) → overlay,
///   committing the text first; `.unsupported` beeps without committing.
/// - All remaining keys (typing, Return, arrows, unmapped Cmd keys) → `.textEditor`.
///
/// Without a text box every key goes to the overlay via `KeyCommandMap`.
public enum TextEditingKeyRouter {
    private static let editorCommandKeys: Set<UInt16> = [
        KeyCode.ANSI_C, KeyCode.ANSI_X, KeyCode.ANSI_V, KeyCode.ANSI_A, KeyCode.ANSI_Z,
    ]

    public static func route(
        keyCode: UInt16,
        modifiers: KeyModifiers,
        isRepeat: Bool,
        isTextBoxOpen: Bool
    ) -> KeyRoute {
        let command = KeyCommandMap.command(keyCode: keyCode, modifiers: modifiers, isRepeat: isRepeat)
        guard isTextBoxOpen else { return .overlay(command, commitTextFirst: false) }
        if isEditorShortcut(keyCode: keyCode, modifiers: modifiers) { return .textEditor }
        if command == .escape { return .overlay(.escape, commitTextFirst: true) }
        let isCommandShortcut = modifiers.contains(.command)
        guard isCommandShortcut, let command else { return .textEditor }
        return .overlay(command, commitTextFirst: command != .unsupported)
    }

    private static func isEditorShortcut(keyCode: UInt16, modifiers: KeyModifiers) -> Bool {
        let mods = modifiers.withoutFunction
        return mods.contains(.command)
            && mods.isDisjoint(with: [.option, .control])
            && editorCommandKeys.contains(keyCode)
    }
}
