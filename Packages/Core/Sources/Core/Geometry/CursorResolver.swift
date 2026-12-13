import CoreGraphics

/// The cursor the overlay shows (plan §4.3, report §3.5).
public enum CursorKind: Equatable, Sendable {
    case crosshair
    case resizeLeftRight
    case resizeUpDown
    case openHand
    case closedHand
    /// Drawing tools 0–5: the system cursor is hidden and the chrome draws the brush circle.
    case brush
}

/// Pure mapping from pointer position and editor state to a cursor kind.
public enum CursorResolver {
    /// - Parameters:
    ///   - p: pointer in overlay view points (y-up).
    ///   - selection: the selection on this screen, if any.
    ///   - gesture: the selection-mode gesture in progress, if any.
    ///   - tool: the active tool; `nil` = selection mode.
    ///   - isOverTextBox: pointer is over the open text box's drag margin (text tool only; open hand).
    ///   - isDraggingTextBox: the open text box is being dragged (text tool only; closed hand, plan §4.8).
    public static func cursor(
        at p: CGPoint,
        selection: Selection?,
        gesture: SelectionGesture?,
        tool: Tool?,
        isOverTextBox: Bool = false,
        isDraggingTextBox: Bool = false
    ) -> CursorKind {
        if let tool {
            return toolCursor(tool, isOverTextBox: isOverTextBox, isDraggingTextBox: isDraggingTextBox)
        }
        if let gesture {
            return gestureCursor(gesture)
        }
        switch selection?.hitTest(p) ?? .outside {
        case let .handle(h): return handleCursor(h)
        case .inside: return .openHand
        case .outside: return .crosshair
        }
    }

    private static func toolCursor(_ tool: Tool, isOverTextBox: Bool, isDraggingTextBox: Bool) -> CursorKind {
        guard tool == .text else { return .brush }
        if isDraggingTextBox { return .closedHand }
        return isOverTextBox ? .openHand : .crosshair
    }

    private static func gestureCursor(_ gesture: SelectionGesture) -> CursorKind {
        switch gesture {
        case .creating: .crosshair
        case .moving: .closedHand
        case let .resizing(h, _): handleCursor(h)
        }
    }

    /// Corners: crosshair; left/right edges: left-right resize; top/bottom edges: up-down resize.
    private static func handleCursor(_ h: Handle) -> CursorKind {
        switch h {
        case .bottomLeft, .bottomRight, .topRight, .topLeft: .crosshair
        case .left, .right: .resizeLeftRight
        case .top, .bottom: .resizeUpDown
        }
    }
}
