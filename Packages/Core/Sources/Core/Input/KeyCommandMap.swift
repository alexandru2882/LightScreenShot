import CoreGraphics

/// A keyboard command for the capture overlay (plan §4.5, report §4.6).
public enum OverlayCommand: Equatable, Sendable {
    /// Arrow key direction.
    public enum Arrow: Equatable, Sendable {
        case left, right, up, down
    }

    /// Two-stage Esc: deselect the tool (committing open text), else cancel.
    case escape
    case copy, save, print, close
    case toggleFullscreen
    case undo, redo
    /// Change the current line width by `by` points (clamping is the reducer's job).
    case adjustWidth(by: CGFloat)
    /// Plain arrow moves the selection; `resize` (Shift) moves the right/bottom edge.
    case arrow(Arrow, resize: Bool, isRepeat: Bool)
    /// A removed original shortcut (Cmd+D upload, Cmd+E web edit): the app beeps.
    case unsupported
}

/// Pure key → overlay command mapping. Matches physical key codes only (plan §10 #4).
///
/// Modifier rules (the plan is silent; chosen for simplicity):
/// - The `.function` flag is always ignored (AppKit sets it on arrows).
/// - Cmd shortcuts require Command and no Option/Control; Shift is ignored except that
///   Cmd+Shift+Z is redo.
/// - Arrows require no Command/Option/Control; Shift selects resize.
/// - Esc maps to `.escape` with any modifiers. Return / Enter are unbound.
/// - `isRepeat` only affects arrows (step 2 pt instead of 1 pt).
public enum KeyCommandMap {
    /// Width change per Cmd+plus / Cmd+minus press (report §4.6: ±1.0).
    public static let WIDTH_STEP: CGFloat = 1

    /// The command for a key event, or `nil` when the key is not an overlay shortcut.
    public static func command(keyCode: UInt16, modifiers: KeyModifiers, isRepeat: Bool) -> OverlayCommand? {
        if keyCode == KeyCode.ESCAPE { return .escape }
        let mods = modifiers.withoutFunction
        if mods.contains(.command) {
            return commandShortcut(keyCode: keyCode, modifiers: mods)
        }
        return arrowCommand(keyCode: keyCode, modifiers: mods, isRepeat: isRepeat)
    }

    private static let commandKeys: [UInt16: OverlayCommand] = [
        KeyCode.ANSI_S: .save,
        KeyCode.ANSI_C: .copy,
        KeyCode.ANSI_X: .close,
        KeyCode.ANSI_P: .print,
        KeyCode.ANSI_A: .toggleFullscreen,
        KeyCode.ANSI_F: .toggleFullscreen,
        KeyCode.ANSI_Z: .undo,
        KeyCode.ANSI_D: .unsupported,
        KeyCode.ANSI_E: .unsupported,
        KeyCode.KEYPAD_PLUS: .adjustWidth(by: WIDTH_STEP),
        KeyCode.ANSI_EQUAL: .adjustWidth(by: WIDTH_STEP),
        KeyCode.KEYPAD_MINUS: .adjustWidth(by: -WIDTH_STEP),
        KeyCode.ANSI_MINUS: .adjustWidth(by: -WIDTH_STEP),
    ]

    private static let arrowKeys: [UInt16: OverlayCommand.Arrow] = [
        KeyCode.LEFT_ARROW: .left,
        KeyCode.RIGHT_ARROW: .right,
        KeyCode.UP_ARROW: .up,
        KeyCode.DOWN_ARROW: .down,
    ]

    private static func commandShortcut(keyCode: UInt16, modifiers: KeyModifiers) -> OverlayCommand? {
        guard modifiers.isDisjoint(with: [.option, .control]) else { return nil }
        if keyCode == KeyCode.ANSI_Z && modifiers.contains(.shift) { return .redo }
        return commandKeys[keyCode]
    }

    private static func arrowCommand(keyCode: UInt16, modifiers: KeyModifiers, isRepeat: Bool) -> OverlayCommand? {
        guard let arrow = arrowKeys[keyCode], modifiers.isDisjoint(with: [.option, .control]) else {
            return nil
        }
        return .arrow(arrow, resize: modifiers.contains(.shift), isRepeat: isRepeat)
    }
}
