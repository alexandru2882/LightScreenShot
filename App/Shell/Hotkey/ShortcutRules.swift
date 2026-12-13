import Core

/// Why a recorded shortcut was not accepted (plan C6, C7).
nonisolated enum ShortcutRejection: Equatable, Sendable {
    /// Core `ShortcutValidator` refused it (modifiers, Option-only on macOS 15+, screenshot keys).
    case invalid(ShortcutValidation.Reason)
    /// Already used by an enabled system-wide shortcut.
    case takenBySystem
    /// Already used by an item of the app's main menu.
    case usedByMenuItem(String)

    /// Inline, non-modal message for the recorder.
    var message: String {
        switch self {
        case .invalid(let reason): reason.message
        case .takenBySystem:
            "This shortcut is used by macOS. Choose another, or change it in System Settings › Keyboard › Keyboard Shortcuts."
        case .usedByMenuItem(let title): "This shortcut is already used by the “\(title)” menu item."
        }
    }
}

nonisolated enum ShortcutDecision: Equatable, Sendable {
    case accepted
    case rejected(ShortcutRejection)
}

/// Every rule a new capture shortcut must pass before it is kept.
/// Order: Core validator → system shortcut → main-menu conflict.
nonisolated enum ShortcutRules {
    static func evaluate(
        _ shortcut: RecordedShortcut, conflictingMenuItemTitle: String?, macOSMajorVersion: Int
    ) -> ShortcutDecision {
        let validation = ShortcutValidator.validate(
            keyCode: shortcut.keyCode, modifiers: shortcut.modifiers, macOSMajorVersion: macOSMajorVersion)
        if case .invalid(let reason) = validation {
            return .rejected(.invalid(reason))
        }
        if shortcut.isTakenBySystem {
            return .rejected(.takenBySystem)
        }
        if let conflictingMenuItemTitle {
            return .rejected(.usedByMenuItem(conflictingMenuItemTitle))
        }
        return .accepted
    }
}
