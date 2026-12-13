import CoreGraphics
import Foundation

/// A tool stroke in progress (tools 0–5). Freehand tools keep every distinct point; the other
/// tools keep only the first and the latest point.
public struct DrawingStroke: Equatable, Sendable {
    public let tool: Tool
    public let displayID: CGDirectDisplayID
    public let points: [CGPoint]
    public let id: UUID

    public init(tool: Tool, displayID: CGDirectDisplayID, points: [CGPoint], id: UUID = UUID()) {
        self.tool = tool
        self.displayID = displayID
        self.points = points
        self.id = id
    }

    /// The stroke extended to `point`; a freehand repeat of the last point is skipped.
    public func appending(_ point: CGPoint) -> DrawingStroke {
        let isFreehand = tool == .pencil || tool == .marker
        let next: [CGPoint]
        if isFreehand {
            next = points.last == point ? points : points + [point]
        } else {
            next = Array(points.prefix(1)) + [point]
        }
        return DrawingStroke(tool: tool, displayID: displayID, points: next, id: id)
    }
}

/// The mouse gesture between mouse-down and mouse-up (toolbars are hidden while it exists).
public enum PointerGesture: Equatable, Sendable {
    /// Selection mode on `displayID`; the geometry lives in `SelectionState.gesture`.
    case selecting(CGDirectDisplayID)
    case drawing(DrawingStroke)
    /// Dragging the open text box; `last` is the previous pointer position.
    case movingText(last: CGPoint)
}

/// The single source of truth of one overlay session (plan §3.8).
///
/// Setters are internal: outside the module the state is read-only, and the reducer only derives new
/// copies through `updating(_:)`, never changing a value it was given.
///
/// Equality: `CapturedDisplay` is not `Equatable`, so captures are equal when they have the same keys,
/// the same `ScreenDescriptor`s and the same `CGImage` instances (identity, not pixels).
public struct EditorState: Sendable {
    public internal(set) var captures: [CGDirectDisplayID: CapturedDisplay]
    /// Overlay view-local bounds per display, in points.
    public internal(set) var screenBounds: [CGDirectDisplayID: CGRect]
    /// One selection across all screens; nil = idle (no selection).
    public internal(set) var selection: SelectionState?
    /// nil = selection mode.
    public internal(set) var tool: Tool?
    public internal(set) var color: RGBAColor
    public internal(set) var lineWidth: CGFloat
    public internal(set) var fontSize: CGFloat
    public internal(set) var history: History<AnnotationDocument>
    public internal(set) var textDraft: TextDraft?
    public internal(set) var pointer: PointerGesture?
    /// The screen last clicked or activated (key overlay); target of Cmd+A without a selection.
    public internal(set) var activeDisplayID: CGDirectDisplayID?

    /// Session start (plan §3.5 step 4, §10 #5): colour from preferences, default width and font
    /// size, no selection, no tool, empty history.
    public static func initial(
        captures: [CGDirectDisplayID: CapturedDisplay],
        screens: [CGDirectDisplayID: CGRect],
        color: RGBAColor
    ) -> EditorState {
        initial(
            captures: captures, screens: screens, color: color,
            lineWidth: CoreConstants.DEFAULT_LINE_WIDTH, fontSize: CoreConstants.DEFAULT_FONT_SIZE)
    }

    /// Session start carrying the width and font size of the previous session of this app run
    /// (plan §3.8, §10 #5: they last until quit and are never saved), clamped to their ranges.
    public static func initial(
        captures: [CGDirectDisplayID: CapturedDisplay],
        screens: [CGDirectDisplayID: CGRect],
        color: RGBAColor,
        lineWidth: CGFloat,
        fontSize: CGFloat
    ) -> EditorState {
        EditorState(
            captures: captures, screenBounds: screens, selection: nil, tool: nil, color: color,
            lineWidth: lineWidth.clamped(to: CoreConstants.LINE_WIDTH_RANGE),
            fontSize: fontSize.clamped(to: CoreConstants.FONT_SIZE_RANGE),
            history: History(AnnotationDocument.empty), textDraft: nil, pointer: nil, activeDisplayID: nil)
    }

    /// The committed annotations.
    public var document: AnnotationDocument { history.present }

    public var strokeStyle: StrokeStyle { StrokeStyle(color: color, width: lineWidth) }

    /// The live draft of the stroke in progress, built from tool, points and the current style.
    public var draft: Annotation? {
        guard case .drawing(let stroke) = pointer else { return nil }
        return Annotation.draft(
            tool: stroke.tool, points: stroke.points, style: strokeStyle, fontSize: fontSize,
            displayID: stroke.displayID, id: stroke.id)
    }

    public var isMouseDown: Bool { pointer != nil }

    /// What the overlay of `displayID` draws: committed annotations of that screen without the text being
    /// edited (the editor shows it), plus the live draft when it is on that screen.
    public func annotations(on displayID: CGDirectDisplayID) -> [Annotation] {
        let editingID = textDraft?.original?.id
        let committed = document.filtered(displayID: displayID).items.filter { $0.id != editingID }
        let live = draft.map { $0.displayID == displayID ? [$0] : [] } ?? []
        return committed + live
    }

    /// Capture pixels per point of `displayID`; 1 without a capture.
    func scale(for displayID: CGDirectDisplayID) -> CGFloat {
        captures[displayID]?.scale ?? 1
    }

    /// A copy with `change` applied.
    func updating(_ change: (inout EditorState) -> Void) -> EditorState {
        var copy = self
        change(&copy)
        return copy
    }
}

extension EditorState: Equatable {
    public static func == (lhs: EditorState, rhs: EditorState) -> Bool {
        sameCaptures(lhs.captures, rhs.captures)
            && lhs.screenBounds == rhs.screenBounds
            && lhs.selection == rhs.selection
            && lhs.tool == rhs.tool
            && lhs.color == rhs.color
            && lhs.lineWidth == rhs.lineWidth
            && lhs.fontSize == rhs.fontSize
            && lhs.history == rhs.history
            && lhs.textDraft == rhs.textDraft
            && lhs.pointer == rhs.pointer
            && lhs.activeDisplayID == rhs.activeDisplayID
    }

    private static func sameCaptures(
        _ lhs: [CGDirectDisplayID: CapturedDisplay], _ rhs: [CGDirectDisplayID: CapturedDisplay]
    ) -> Bool {
        lhs.count == rhs.count && lhs.allSatisfy { key, value in
            guard let other = rhs[key] else { return false }
            return other.screen == value.screen && other.image === value.image
        }
    }
}
