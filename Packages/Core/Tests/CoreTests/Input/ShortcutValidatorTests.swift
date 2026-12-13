import Testing
@testable import Core

@Suite struct ShortcutValidatorTests {
    private func validate(
        _ keyCode: UInt16,
        _ modifiers: KeyModifiers,
        macOS: Int = 14
    ) -> ShortcutValidation {
        ShortcutValidator.validate(keyCode: keyCode, modifiers: modifiers, macOSMajorVersion: macOS)
    }

    @Test func requiresCmdOrCtrlUnlessFunctionKey() {
        #expect(validate(KeyCode.ANSI_9, [.command, .shift]) == .valid)
        #expect(validate(KeyCode.ANSI_A, .command) == .valid)
        #expect(validate(KeyCode.ANSI_A, .control) == .valid)
        #expect(validate(KeyCode.ANSI_A, []) == .invalid(.requiresCommandOrControl))
        #expect(validate(KeyCode.ANSI_A, .shift) == .invalid(.requiresCommandOrControl))
        #expect(validate(KeyCode.ANSI_A, .option) == .invalid(.requiresCommandOrControl))
        #expect(validate(KeyCode.F5, []) == .valid)
        #expect(validate(KeyCode.F12, .shift) == .valid)
        #expect(validate(KeyCode.F20, [.command, .option]) == .valid)
    }

    @Test func everyFunctionKeyIsRecognised() {
        for keyCode in KeyCode.FUNCTION_KEYS {
            #expect(KeyCode.isFunctionKey(keyCode))
            #expect(validate(keyCode, []) == .valid)
        }
        #expect(KeyCode.FUNCTION_KEYS.count == 20)
        #expect(!KeyCode.isFunctionKey(KeyCode.ANSI_A))
    }

    @Test func optionOnlySpaceEscAllowedOnMacOS14RejectedOn15() {
        #expect(validate(KeyCode.SPACE, .option, macOS: 14) == .valid)
        #expect(validate(KeyCode.ESCAPE, .option, macOS: 14) == .valid)
        #expect(validate(KeyCode.SPACE, [.option, .shift], macOS: 14) == .valid)
        #expect(validate(KeyCode.SPACE, .option, macOS: 15) == .invalid(.optionOnlyUnsupported))
        #expect(validate(KeyCode.ESCAPE, [.option, .shift], macOS: 26) == .invalid(.optionOnlyUnsupported))
        #expect(validate(KeyCode.F1, .option, macOS: 15) == .invalid(.optionOnlyUnsupported))
        #expect(validate(KeyCode.SPACE, [.option, .command], macOS: 15) == .valid)
    }

    @Test func systemScreenshotShortcutsConflict() {
        #expect(validate(KeyCode.ANSI_3, [.command, .shift]) == .invalid(.systemScreenshotShortcut))
        #expect(validate(KeyCode.ANSI_4, [.command, .shift]) == .invalid(.systemScreenshotShortcut))
        #expect(validate(KeyCode.ANSI_5, [.command, .shift]) == .invalid(.systemScreenshotShortcut))
        #expect(validate(KeyCode.ANSI_3, [.command, .control, .shift]) == .invalid(.systemScreenshotShortcut))
        #expect(validate(KeyCode.ANSI_4, [.command, .control, .shift]) == .invalid(.systemScreenshotShortcut))
        #expect(validate(KeyCode.ANSI_5, [.command, .control, .shift]) == .valid)
        #expect(validate(KeyCode.ANSI_3, .command) == .valid)
        #expect(validate(KeyCode.ANSI_3, [.command, .shift, .function]) == .invalid(.systemScreenshotShortcut))
    }

    @Test func messagesAreUserFacing() {
        #expect(ShortcutValidation.valid.message == nil)
        let reasons: [ShortcutValidation.Reason] = [
            .requiresCommandOrControl, .optionOnlyUnsupported, .systemScreenshotShortcut,
        ]
        let messages = reasons.map(\.message)
        #expect(Set(messages).count == reasons.count)
        #expect(messages.allSatisfy { !$0.isEmpty })
        #expect(ShortcutValidation.invalid(.systemScreenshotShortcut).message == ShortcutValidation.Reason.systemScreenshotShortcut.message)
        #expect(ShortcutValidation.valid.isValid)
        #expect(!ShortcutValidation.invalid(.requiresCommandOrControl).isValid)
    }
}
