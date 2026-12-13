import AppKit
import Core

/// The system cursor calls the overlay needs; faked in tests.
protocol CursorSystem: AnyObject {
    func hide()
    func unhide()
    func set(_ kind: CursorKind)
    /// Back to the arrow cursor.
    func reset()
}

final class LiveCursorSystem: CursorSystem {
    func hide() { NSCursor.hide() }
    func unhide() { NSCursor.unhide() }
    func set(_ kind: CursorKind) { Self.cursor(for: kind).set() }
    func reset() { NSCursor.arrow.set() }

    static func cursor(for kind: CursorKind) -> NSCursor {
        switch kind {
        case .crosshair, .brush: .crosshair
        case .resizeLeftRight: .resizeLeftRight
        case .resizeUpDown: .resizeUpDown
        case .openHand: .openHand
        case .closedHand: .closedHand
        }
    }
}

/// Balances every hide with exactly one unhide (plan §4.3), so the cursor is visible after any exit.
/// The overlay hides the cursor while a drawing stroke is in progress (H12) and calls `restore()` on close.
final class CursorController {
    private let system: any CursorSystem
    private(set) var isHidden = false

    init(system: any CursorSystem = LiveCursorSystem()) {
        self.system = system
    }

    func setHidden(_ hidden: Bool) {
        guard hidden != isHidden else { return }
        isHidden = hidden
        if hidden { system.hide() } else { system.unhide() }
    }

    /// Shows the cursor for `kind`; the brush uses the crosshair while the mouse is up (the chrome draws
    /// the brush circle).
    func show(_ kind: CursorKind) {
        system.set(kind == .brush ? .crosshair : kind)
    }

    /// Visible arrow cursor, whatever happened before.
    func restore() {
        setHidden(false)
        system.reset()
    }
}
