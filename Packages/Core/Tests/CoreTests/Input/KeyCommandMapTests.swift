import Testing
@testable import Core

@Suite struct KeyCommandMapTests {
    private func map(
        _ keyCode: UInt16,
        _ modifiers: KeyModifiers = [],
        isRepeat: Bool = false
    ) -> OverlayCommand? {
        KeyCommandMap.command(keyCode: keyCode, modifiers: modifiers, isRepeat: isRepeat)
    }

    @Test func cmdKeysMapToActions() {
        #expect(map(KeyCode.ANSI_S, .command) == .save)
        #expect(map(KeyCode.ANSI_C, .command) == .copy)
        #expect(map(KeyCode.ANSI_X, .command) == .close)
        #expect(map(KeyCode.ANSI_P, .command) == .print)
        #expect(map(KeyCode.ANSI_A, .command) == .toggleFullscreen)
        #expect(map(KeyCode.ANSI_F, .command) == .toggleFullscreen)
        #expect(map(KeyCode.ANSI_Z, .command) == .undo)
        #expect(map(KeyCode.ANSI_Z, [.command, .shift]) == .redo)
        #expect(map(KeyCode.ANSI_D, .command) == .unsupported)
        #expect(map(KeyCode.ANSI_E, .command) == .unsupported)
    }

    @Test func lettersWithoutCommandAreUnbound() {
        #expect(map(KeyCode.ANSI_S) == nil)
        #expect(map(KeyCode.ANSI_C, .shift) == nil)
        #expect(map(KeyCode.ANSI_Z, .control) == nil)
    }

    @Test func cmdWithOptionOrControlIsUnbound() {
        #expect(map(KeyCode.ANSI_S, [.command, .option]) == nil)
        #expect(map(KeyCode.ANSI_C, [.command, .control]) == nil)
    }

    @Test func shiftIsIgnoredExceptForZ() {
        #expect(map(KeyCode.ANSI_S, [.command, .shift]) == .save)
    }

    @Test func functionFlagIsIgnored() {
        #expect(map(KeyCode.ANSI_C, [.command, .function]) == .copy)
        #expect(map(KeyCode.LEFT_ARROW, .function) == .arrow(.left, resize: false, isRepeat: false))
    }

    @Test func unknownCmdKeyIsUnbound() {
        #expect(map(KeyCode.ANSI_V, .command) == nil)
        #expect(map(KeyCode.SPACE, .command) == nil)
    }

    @Test func escapeMapsToEscapeWithAnyModifiers() {
        #expect(map(KeyCode.ESCAPE) == .escape)
        #expect(map(KeyCode.ESCAPE, .command) == .escape)
        #expect(map(KeyCode.ESCAPE, isRepeat: true) == .escape)
    }

    @Test func returnAndEnterAreUnbound() {
        #expect(map(KeyCode.RETURN) == nil)
        #expect(map(KeyCode.KEYPAD_ENTER) == nil)
        #expect(map(KeyCode.RETURN, .command) == nil)
    }

    @Test func widthKeysAdjustByOne() {
        #expect(map(KeyCode.KEYPAD_PLUS, .command) == .adjustWidth(by: 1))
        #expect(map(KeyCode.ANSI_EQUAL, .command) == .adjustWidth(by: 1))
        #expect(map(KeyCode.ANSI_EQUAL, [.command, .shift]) == .adjustWidth(by: 1))
        #expect(map(KeyCode.KEYPAD_MINUS, .command) == .adjustWidth(by: -1))
        #expect(map(KeyCode.ANSI_MINUS, .command) == .adjustWidth(by: -1))
        #expect(map(KeyCode.KEYPAD_PLUS) == nil)
        #expect(map(KeyCode.ANSI_MINUS) == nil)
    }

    @Test func arrowsMoveAndShiftArrowsResize() {
        #expect(map(KeyCode.LEFT_ARROW) == .arrow(.left, resize: false, isRepeat: false))
        #expect(map(KeyCode.RIGHT_ARROW) == .arrow(.right, resize: false, isRepeat: false))
        #expect(map(KeyCode.UP_ARROW, isRepeat: true) == .arrow(.up, resize: false, isRepeat: true))
        #expect(map(KeyCode.DOWN_ARROW, .shift) == .arrow(.down, resize: true, isRepeat: false))
        #expect(map(KeyCode.RIGHT_ARROW, .shift, isRepeat: true) == .arrow(.right, resize: true, isRepeat: true))
    }

    @Test func arrowsWithCommandOptionOrControlAreUnbound() {
        #expect(map(KeyCode.LEFT_ARROW, .command) == nil)
        #expect(map(KeyCode.UP_ARROW, .option) == nil)
        #expect(map(KeyCode.DOWN_ARROW, .control) == nil)
    }

    @Test func plainUnknownKeyIsUnbound() {
        #expect(map(KeyCode.SPACE) == nil)
        #expect(map(KeyCode.F1) == nil)
    }
}
