import CoreGraphics

/// The mouse gesture in progress in selection mode.
public enum SelectionGesture: Equatable, Sendable {
    case creating(anchor: CGPoint)
    case moving(start: CGPoint, original: CGRect)
    case resizing(Handle, original: CGRect)
}

/// Selection state of the one screen that owns the selection (plan §3.8, §4.4).
public struct SelectionState: Equatable, Sendable {
    public let displayID: CGDirectDisplayID
    public let selection: Selection?
    public let gesture: SelectionGesture?
    /// The rect saved by the full-screen toggle, restored by the next toggle.
    public let preFullscreen: CGRect?

    public init(
        displayID: CGDirectDisplayID,
        selection: Selection? = nil,
        gesture: SelectionGesture? = nil,
        preFullscreen: CGRect? = nil
    ) {
        self.displayID = displayID
        self.selection = selection
        self.gesture = gesture
        self.preFullscreen = preFullscreen
    }
}

public enum ArrowKey: CaseIterable, Sendable {
    case left, right, up, down
}

/// Input events in selection mode (positions in overlay view points, y-up).
public enum SelectionEvent: Equatable, Sendable {
    case mouseDown(CGPoint, clickCount: Int)
    case mouseDragged(CGPoint)
    case mouseUp(CGPoint)
    /// `resize` = Shift held; `isRepeat` = key auto-repeat.
    case arrow(ArrowKey, resize: Bool, isRepeat: Bool)
    case toggleFullscreen
    case clear
}
