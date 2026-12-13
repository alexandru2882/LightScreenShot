/// Physical (layout-independent) virtual key codes, as delivered by `NSEvent.keyCode`.
///
/// Values are the Carbon `kVK_*` constants from HIToolbox `Events.h`
/// (Carbon.framework/Frameworks/HIToolbox.framework/Headers/Events.h), copied here so Core
/// does not import Carbon. Names mirror the Carbon names (`kVK_ANSI_A` → `ANSI_A`).
/// ANSI letter codes name the key *position* on a US ANSI keyboard (plan §10 #4, report §4.6).
public enum KeyCode {
    // MARK: Letters (kVK_ANSI_*)
    public static let ANSI_A: UInt16 = 0x00  // kVK_ANSI_A
    public static let ANSI_S: UInt16 = 0x01  // kVK_ANSI_S
    public static let ANSI_D: UInt16 = 0x02  // kVK_ANSI_D
    public static let ANSI_F: UInt16 = 0x03  // kVK_ANSI_F
    public static let ANSI_H: UInt16 = 0x04  // kVK_ANSI_H
    public static let ANSI_G: UInt16 = 0x05  // kVK_ANSI_G
    public static let ANSI_Z: UInt16 = 0x06  // kVK_ANSI_Z
    public static let ANSI_X: UInt16 = 0x07  // kVK_ANSI_X
    public static let ANSI_C: UInt16 = 0x08  // kVK_ANSI_C
    public static let ANSI_V: UInt16 = 0x09  // kVK_ANSI_V
    public static let ANSI_B: UInt16 = 0x0B  // kVK_ANSI_B
    public static let ANSI_Q: UInt16 = 0x0C  // kVK_ANSI_Q
    public static let ANSI_W: UInt16 = 0x0D  // kVK_ANSI_W
    public static let ANSI_E: UInt16 = 0x0E  // kVK_ANSI_E
    public static let ANSI_R: UInt16 = 0x0F  // kVK_ANSI_R
    public static let ANSI_P: UInt16 = 0x23  // kVK_ANSI_P

    // MARK: Digits and punctuation
    public static let ANSI_1: UInt16 = 0x12  // kVK_ANSI_1
    public static let ANSI_2: UInt16 = 0x13  // kVK_ANSI_2
    public static let ANSI_3: UInt16 = 0x14  // kVK_ANSI_3
    public static let ANSI_4: UInt16 = 0x15  // kVK_ANSI_4
    public static let ANSI_6: UInt16 = 0x16  // kVK_ANSI_6
    public static let ANSI_5: UInt16 = 0x17  // kVK_ANSI_5
    public static let ANSI_EQUAL: UInt16 = 0x18  // kVK_ANSI_Equal
    public static let ANSI_9: UInt16 = 0x19  // kVK_ANSI_9
    public static let ANSI_7: UInt16 = 0x1A  // kVK_ANSI_7
    public static let ANSI_MINUS: UInt16 = 0x1B  // kVK_ANSI_Minus
    public static let ANSI_8: UInt16 = 0x1C  // kVK_ANSI_8
    public static let ANSI_0: UInt16 = 0x1D  // kVK_ANSI_0

    // MARK: Keypad
    public static let KEYPAD_PLUS: UInt16 = 0x45  // kVK_ANSI_KeypadPlus
    public static let KEYPAD_ENTER: UInt16 = 0x4C  // kVK_ANSI_KeypadEnter
    public static let KEYPAD_MINUS: UInt16 = 0x4E  // kVK_ANSI_KeypadMinus

    // MARK: Layout-independent keys
    public static let RETURN: UInt16 = 0x24  // kVK_Return
    public static let TAB: UInt16 = 0x30  // kVK_Tab
    public static let SPACE: UInt16 = 0x31  // kVK_Space
    public static let DELETE: UInt16 = 0x33  // kVK_Delete
    public static let ESCAPE: UInt16 = 0x35  // kVK_Escape
    public static let LEFT_ARROW: UInt16 = 0x7B  // kVK_LeftArrow
    public static let RIGHT_ARROW: UInt16 = 0x7C  // kVK_RightArrow
    public static let DOWN_ARROW: UInt16 = 0x7D  // kVK_DownArrow
    public static let UP_ARROW: UInt16 = 0x7E  // kVK_UpArrow

    // MARK: Function keys (kVK_F1 … kVK_F20)
    public static let F1: UInt16 = 0x7A  // kVK_F1
    public static let F2: UInt16 = 0x78  // kVK_F2
    public static let F3: UInt16 = 0x63  // kVK_F3
    public static let F4: UInt16 = 0x76  // kVK_F4
    public static let F5: UInt16 = 0x60  // kVK_F5
    public static let F6: UInt16 = 0x61  // kVK_F6
    public static let F7: UInt16 = 0x62  // kVK_F7
    public static let F8: UInt16 = 0x64  // kVK_F8
    public static let F9: UInt16 = 0x65  // kVK_F9
    public static let F10: UInt16 = 0x6D  // kVK_F10
    public static let F11: UInt16 = 0x67  // kVK_F11
    public static let F12: UInt16 = 0x6F  // kVK_F12
    public static let F13: UInt16 = 0x69  // kVK_F13
    public static let F14: UInt16 = 0x6B  // kVK_F14
    public static let F15: UInt16 = 0x71  // kVK_F15
    public static let F16: UInt16 = 0x6A  // kVK_F16
    public static let F17: UInt16 = 0x40  // kVK_F17
    public static let F18: UInt16 = 0x4F  // kVK_F18
    public static let F19: UInt16 = 0x50  // kVK_F19
    public static let F20: UInt16 = 0x5A  // kVK_F20

    /// F1–F20. Same set as MASShortcut's `isValid` bitmap 0x542aebf04018001 on `keyCode - 0x40` (report §2.4).
    public static let FUNCTION_KEYS: Set<UInt16> = [
        F1, F2, F3, F4, F5, F6, F7, F8, F9, F10,
        F11, F12, F13, F14, F15, F16, F17, F18, F19, F20,
    ]

    /// Whether `keyCode` is one of F1–F20.
    public static func isFunctionKey(_ keyCode: UInt16) -> Bool {
        FUNCTION_KEYS.contains(keyCode)
    }
}

/// Modifier keys held during a key event; a Core mirror of the relevant `NSEvent.ModifierFlags`.
public struct KeyModifiers: OptionSet, Hashable, Sendable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let command = KeyModifiers(rawValue: 1 << 0)
    public static let shift = KeyModifiers(rawValue: 1 << 1)
    public static let option = KeyModifiers(rawValue: 1 << 2)
    public static let control = KeyModifiers(rawValue: 1 << 3)
    /// The Fn flag; AppKit also sets it for arrows and other navigation keys.
    public static let function = KeyModifiers(rawValue: 1 << 4)

    /// The four "real" modifiers, without `.function`.
    public static let deviceIndependent: KeyModifiers = [.command, .shift, .option, .control]

    /// `self` without the `.function` flag.
    public var withoutFunction: KeyModifiers {
        intersection(.deviceIndependent)
    }
}
