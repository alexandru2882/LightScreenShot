/// Result of validating a global hotkey candidate.
public enum ShortcutValidation: Equatable, Sendable {
    case valid
    case invalid(Reason)

    /// Why a shortcut was rejected.
    public enum Reason: Equatable, Sendable {
        /// Not a function key and neither Command nor Control held (report §2.4).
        case requiresCommandOrControl
        /// Only Option or Option+Shift held; `RegisterEventHotKey` refuses these on macOS 15+ (plan C6).
        case optionOnlyUnsupported
        /// Collides with a macOS screenshot shortcut (Cmd+Shift+3/4/5, Cmd+Ctrl+Shift+3/4; plan C7).
        case systemScreenshotShortcut

        /// Inline, user-facing explanation for the shortcut recorder.
        public var message: String {
            switch self {
            case .requiresCommandOrControl:
                "The shortcut must include Command or Control, unless it uses a function key."
            case .optionOnlyUnsupported:
                "This version of macOS does not allow shortcuts that use only Option or Option-Shift."
            case .systemScreenshotShortcut:
                "This combination is already used by a macOS screenshot shortcut."
            }
        }
    }

    public var isValid: Bool { self == .valid }

    /// The rejection message, or `nil` when valid.
    public var message: String? {
        switch self {
        case .valid: nil
        case .invalid(let reason): reason.message
        }
    }
}

/// Pure validation of a global hotkey (plan §2.3 C6/C7, report §2.4). The macOS major version
/// is injected so both the macOS 14 and 15+ rules are testable.
///
/// Order: system screenshot conflict → Option-only on macOS 15+ → function key (any modifiers)
/// → Command or Control → Option(+Shift) with Space/Esc → otherwise invalid.
public enum ShortcutValidator {
    /// First macOS major version where option-only hotkeys are refused.
    public static let OPTION_ONLY_REJECTED_FROM_MACOS = 15

    private static let optionOnlyCombinations: Set<KeyModifiers> = [[.option], [.option, .shift]]
    private static let optionOnlyAllowedKeys: Set<UInt16> = [KeyCode.SPACE, KeyCode.ESCAPE]

    private struct Combination: Hashable {
        let keyCode: UInt16
        let modifiers: KeyModifiers
    }

    private static let systemScreenshotCombinations: Set<Combination> = [
        Combination(keyCode: KeyCode.ANSI_3, modifiers: [.command, .shift]),
        Combination(keyCode: KeyCode.ANSI_4, modifiers: [.command, .shift]),
        Combination(keyCode: KeyCode.ANSI_5, modifiers: [.command, .shift]),
        Combination(keyCode: KeyCode.ANSI_3, modifiers: [.command, .control, .shift]),
        Combination(keyCode: KeyCode.ANSI_4, modifiers: [.command, .control, .shift]),
    ]

    public static func validate(keyCode: UInt16, modifiers: KeyModifiers, macOSMajorVersion: Int) -> ShortcutValidation {
        let mods = modifiers.withoutFunction
        if systemScreenshotCombinations.contains(Combination(keyCode: keyCode, modifiers: mods)) {
            return .invalid(.systemScreenshotShortcut)
        }
        let isOptionOnly = optionOnlyCombinations.contains(mods)
        if isOptionOnly && macOSMajorVersion >= OPTION_ONLY_REJECTED_FROM_MACOS {
            return .invalid(.optionOnlyUnsupported)
        }
        if KeyCode.isFunctionKey(keyCode) || !mods.isDisjoint(with: [.command, .control]) {
            return .valid
        }
        if isOptionOnly && optionOnlyAllowedKeys.contains(keyCode) {
            return .valid
        }
        return .invalid(.requiresCommandOrControl)
    }
}
