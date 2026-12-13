import Testing
@testable import Core

/// Spot-checks against HIToolbox Events.h (kVK_*) values.
@Suite struct KeyCodeTests {
    @Test func letterCodesMatchCarbon() {
        #expect(KeyCode.ANSI_A == 0x00)
        #expect(KeyCode.ANSI_S == 0x01)
        #expect(KeyCode.ANSI_D == 0x02)
        #expect(KeyCode.ANSI_F == 0x03)
        #expect(KeyCode.ANSI_Z == 0x06)
        #expect(KeyCode.ANSI_X == 0x07)
        #expect(KeyCode.ANSI_C == 0x08)
        #expect(KeyCode.ANSI_V == 0x09)
        #expect(KeyCode.ANSI_E == 0x0E)
        #expect(KeyCode.ANSI_P == 0x23)
        #expect(KeyCode.ANSI_9 == 0x19)
    }

    @Test func specialCodesMatchCarbon() {
        #expect(KeyCode.ESCAPE == 0x35)
        #expect(KeyCode.RETURN == 0x24)
        #expect(KeyCode.KEYPAD_ENTER == 0x4C)
        #expect(KeyCode.SPACE == 0x31)
        #expect(KeyCode.KEYPAD_PLUS == 0x45)
        #expect(KeyCode.KEYPAD_MINUS == 0x4E)
        #expect(KeyCode.ANSI_EQUAL == 0x18)
        #expect(KeyCode.ANSI_MINUS == 0x1B)
        #expect(KeyCode.LEFT_ARROW == 0x7B)
        #expect(KeyCode.RIGHT_ARROW == 0x7C)
        #expect(KeyCode.DOWN_ARROW == 0x7D)
        #expect(KeyCode.UP_ARROW == 0x7E)
        #expect(KeyCode.F1 == 0x7A)
        #expect(KeyCode.F17 == 0x40)
        #expect(KeyCode.F20 == 0x5A)
    }

    @Test func modifiersAreDistinctOptionSet() {
        let all: KeyModifiers = [.command, .shift, .option, .control, .function]
        #expect(all.rawValue == 0b11111)
        #expect(KeyModifiers.command.isDisjoint(with: .shift))
    }
}
