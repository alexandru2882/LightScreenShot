import AppKit
import Core
import Testing
@testable import ScreenshotApp

@Suite("OverlayInputHandler")
struct OverlayInputHandlerTests {
    private func key(_ code: UInt16, _ modifiers: KeyModifiers = [], isRepeat: Bool = false) -> KeyInput {
        KeyInput(keyCode: code, modifiers: modifiers, isRepeat: isRepeat)
    }

    @Test func modifierFlagsMapToCoreModifiers() {
        let flags: NSEvent.ModifierFlags = [.command, .shift, .option, .control, .function, .capsLock]
        #expect(KeyModifiers(flags) == [.command, .shift, .option, .control, .function])
        #expect(KeyModifiers(NSEvent.ModifierFlags()) == [])
    }

    @Test func cmdShortcutsAreKeyEquivalentsWithoutTextBox() {
        #expect(OverlayInputHandler.keyEquivalent(key(KeyCode.ANSI_C, .command), isTextBoxOpen: false)
            == .send([.command(.copy)]))
        #expect(OverlayInputHandler.keyEquivalent(key(KeyCode.ANSI_Z, [.command, .shift]), isTextBoxOpen: false)
            == .send([.command(.redo)]))
        #expect(OverlayInputHandler.keyEquivalent(key(KeyCode.ANSI_D, .command), isTextBoxOpen: false)
            == .send([.command(.unsupported)]))
    }

    @Test func nonCommandKeysAreNotKeyEquivalents() {
        #expect(OverlayInputHandler.keyEquivalent(key(KeyCode.LEFT_ARROW), isTextBoxOpen: false) == .pass)
        #expect(OverlayInputHandler.keyEquivalent(key(KeyCode.ANSI_S), isTextBoxOpen: false) == .pass)
        #expect(OverlayInputHandler.keyEquivalent(key(KeyCode.ANSI_Q, .command), isTextBoxOpen: false) == .pass)
    }

    @Test func cmdEditingKeysGoToTheTextEditorWhileTextOpen() {
        let cases: [(KeyInput, TextEditCommand)] = [
            (key(KeyCode.ANSI_C, .command), .copy),
            (key(KeyCode.ANSI_X, .command), .cut),
            (key(KeyCode.ANSI_V, .command), .paste),
            (key(KeyCode.ANSI_A, .command), .selectAll),
            (key(KeyCode.ANSI_Z, .command), .undo),
            (key(KeyCode.ANSI_Z, [.command, .shift]), .redo),
        ]
        for (input, command) in cases {
            #expect(OverlayInputHandler.keyEquivalent(input, isTextBoxOpen: true) == .editText(command))
        }
    }

    @Test func saveAndPrintCommitTextFirst() {
        #expect(OverlayInputHandler.keyEquivalent(key(KeyCode.ANSI_S, .command), isTextBoxOpen: true)
            == .send([.commitText, .command(.save)]))
        #expect(OverlayInputHandler.keyEquivalent(key(KeyCode.ANSI_P, .command), isTextBoxOpen: true)
            == .send([.commitText, .command(.print)]))
    }

    @Test func escapeWithTextOpenCommitsThenEscapes() {
        #expect(OverlayInputHandler.keyDown(key(KeyCode.ESCAPE), isTextBoxOpen: true)
            == .send([.commitText, .command(.escape)]))
    }

    @Test func arrowsAndEscapeAreKeyDownCommands() {
        #expect(OverlayInputHandler.keyDown(key(KeyCode.ESCAPE), isTextBoxOpen: false) == .send([.command(.escape)]))
        #expect(OverlayInputHandler.keyDown(key(KeyCode.UP_ARROW, [.shift, .function], isRepeat: true), isTextBoxOpen: false)
            == .send([.command(.arrow(.up, resize: true, isRepeat: true))]))
    }

    @Test func typingWithTextOpenAndUnboundKeysPass() {
        #expect(OverlayInputHandler.keyDown(key(KeyCode.ANSI_S), isTextBoxOpen: true) == .pass)
        #expect(OverlayInputHandler.keyDown(key(KeyCode.RETURN), isTextBoxOpen: false) == .pass)
        #expect(OverlayInputHandler.keyDown(key(KeyCode.LEFT_ARROW), isTextBoxOpen: true) == .pass)
    }

    @Test func scrollTargetsFontSizeOnlyOverTheTextBox() {
        #expect(OverlayInputHandler.scroll(deltaY: 2.4, overTextBox: true) == .scroll(deltaY: 2.4, overTextBox: true))
        #expect(OverlayInputHandler.scroll(deltaY: -1, overTextBox: false) == .scroll(deltaY: -1, overTextBox: false))
    }
}
