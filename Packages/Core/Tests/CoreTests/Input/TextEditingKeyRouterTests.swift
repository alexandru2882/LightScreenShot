import Testing
@testable import Core

@Suite struct TextEditingKeyRouterTests {
    private func route(
        _ keyCode: UInt16,
        _ modifiers: KeyModifiers = [],
        isTextBoxOpen: Bool = true,
        isRepeat: Bool = false
    ) -> KeyRoute {
        TextEditingKeyRouter.route(
            keyCode: keyCode, modifiers: modifiers, isRepeat: isRepeat, isTextBoxOpen: isTextBoxOpen
        )
    }

    @Test func cmdKeysGoToEditorWhileTextOpen() {
        #expect(route(KeyCode.ANSI_C, .command) == .textEditor)
        #expect(route(KeyCode.ANSI_X, .command) == .textEditor)
        #expect(route(KeyCode.ANSI_V, .command) == .textEditor)
        #expect(route(KeyCode.ANSI_A, .command) == .textEditor)
        #expect(route(KeyCode.ANSI_Z, .command) == .textEditor)
        #expect(route(KeyCode.ANSI_Z, [.command, .shift]) == .textEditor)
    }

    @Test func saveAndPrintCommitFirst() {
        #expect(route(KeyCode.ANSI_S, .command) == .overlay(.save, commitTextFirst: true))
        #expect(route(KeyCode.ANSI_P, .command) == .overlay(.print, commitTextFirst: true))
    }

    @Test func escapeCommitsTextThenGoesToOverlay() {
        #expect(route(KeyCode.ESCAPE) == .overlay(.escape, commitTextFirst: true))
    }

    @Test func plainTypingKeysGoToEditor() {
        #expect(route(KeyCode.ANSI_S) == .textEditor)
        #expect(route(KeyCode.RETURN) == .textEditor)
        #expect(route(KeyCode.LEFT_ARROW) == .textEditor)
        #expect(route(KeyCode.ANSI_C, .shift) == .textEditor)
    }

    @Test func otherOverlayCmdKeysCommitFirst() {
        #expect(route(KeyCode.ANSI_F, .command) == .overlay(.toggleFullscreen, commitTextFirst: true))
        #expect(route(KeyCode.ANSI_EQUAL, .command) == .overlay(.adjustWidth(by: 1), commitTextFirst: true))
    }

    @Test func unsupportedCmdKeysBeepWithoutCommit() {
        #expect(route(KeyCode.ANSI_D, .command) == .overlay(.unsupported, commitTextFirst: false))
        #expect(route(KeyCode.ANSI_E, .command) == .overlay(.unsupported, commitTextFirst: false))
    }

    @Test func unmappedCmdKeysGoToEditor() {
        #expect(route(KeyCode.ANSI_B, .command) == .textEditor)
    }

    @Test func cmdWithOptionOnEditorKeyIsNotEditorShortcut() {
        #expect(route(KeyCode.ANSI_C, [.command, .option]) == .textEditor)
    }

    @Test func everythingGoesToOverlayWhenNoTextBox() {
        #expect(route(KeyCode.ANSI_C, .command, isTextBoxOpen: false) == .overlay(.copy, commitTextFirst: false))
        #expect(route(KeyCode.ANSI_V, .command, isTextBoxOpen: false) == .overlay(nil, commitTextFirst: false))
        #expect(route(KeyCode.ESCAPE, isTextBoxOpen: false) == .overlay(.escape, commitTextFirst: false))
        #expect(
            route(KeyCode.UP_ARROW, isTextBoxOpen: false, isRepeat: true)
                == .overlay(.arrow(.up, resize: false, isRepeat: true), commitTextFirst: false)
        )
    }
}
