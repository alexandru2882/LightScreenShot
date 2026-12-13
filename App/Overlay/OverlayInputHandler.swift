import AppKit
import Core

/// One key press as the overlay sees it (physical key code, plan §10 #4).
struct KeyInput: Equatable, Sendable {
    let keyCode: UInt16
    let modifiers: KeyModifiers
    let isRepeat: Bool
}

extension KeyInput {
    init(event: NSEvent) {
        self.init(keyCode: event.keyCode, modifiers: KeyModifiers(event.modifierFlags), isRepeat: event.isARepeat)
    }
}

extension KeyModifiers {
    /// The Core mirror of the AppKit flags; Caps Lock and other flags are dropped.
    init(_ flags: NSEvent.ModifierFlags) {
        let pairs: [(NSEvent.ModifierFlags, KeyModifiers)] = [
            (.command, .command), (.shift, .shift), (.option, .option), (.control, .control), (.function, .function),
        ]
        self = pairs.reduce(into: KeyModifiers()) { result, pair in
            if flags.contains(pair.0) { result.insert(pair.1) }
        }
    }
}

/// Editing commands sent to the open text box (plan §4.5 table; the app has no Edit menu).
enum TextEditCommand: Equatable, Sendable {
    case copy, cut, paste, selectAll, undo, redo
}

/// What the overlay does with a key.
enum KeyHandling: Equatable, Sendable {
    /// Send these actions to the coordinator, in order.
    case send([EditorAction])
    /// Forward to the text box.
    case editText(TextEditCommand)
    /// Not an overlay key: let AppKit continue.
    case pass
}

/// Translates AppKit input into `EditorAction`s through Core's `TextEditingKeyRouter` /
/// `KeyCommandMap` (plan §4.5). Cmd shortcuts arrive in `performKeyEquivalent`, other keys in `keyDown`.
enum OverlayInputHandler {
    /// Cmd shortcuts only; everything else passes to `keyDown`.
    static func keyEquivalent(_ input: KeyInput, isTextBoxOpen: Bool) -> KeyHandling {
        guard input.modifiers.contains(.command) else { return .pass }
        switch route(input, isTextBoxOpen: isTextBoxOpen) {
        case .textEditor:
            return editCommand(for: input).map(KeyHandling.editText) ?? .pass
        case let .overlay(command, commitTextFirst):
            return handling(command, commitTextFirst: commitTextFirst)
        }
    }

    /// Esc, arrows and any other key reaching the overlay view (no text box first responder).
    static func keyDown(_ input: KeyInput, isTextBoxOpen: Bool) -> KeyHandling {
        switch route(input, isTextBoxOpen: isTextBoxOpen) {
        case .textEditor:
            return .pass
        case let .overlay(command, commitTextFirst):
            return handling(command, commitTextFirst: commitTextFirst)
        }
    }

    /// Scroll wheel: font size over the open text box, else line width (F14). The reducer rounds and clamps.
    static func scroll(deltaY: CGFloat, overTextBox: Bool) -> EditorAction {
        .scroll(deltaY: deltaY, overTextBox: overTextBox)
    }

    private static func route(_ input: KeyInput, isTextBoxOpen: Bool) -> KeyRoute {
        TextEditingKeyRouter.route(
            keyCode: input.keyCode, modifiers: input.modifiers, isRepeat: input.isRepeat, isTextBoxOpen: isTextBoxOpen)
    }

    private static func handling(_ command: OverlayCommand?, commitTextFirst: Bool) -> KeyHandling {
        guard let command else { return .pass }
        return .send(commitTextFirst ? [.commitText, .command(command)] : [.command(command)])
    }

    private static func editCommand(for input: KeyInput) -> TextEditCommand? {
        switch input.keyCode {
        case KeyCode.ANSI_C: .copy
        case KeyCode.ANSI_X: .cut
        case KeyCode.ANSI_V: .paste
        case KeyCode.ANSI_A: .selectAll
        case KeyCode.ANSI_Z: input.modifiers.contains(.shift) ? .redo : .undo
        default: nil
        }
    }
}
