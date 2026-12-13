import CoreGraphics

/// Pure reducer for selection mode (no active tool), plan §4.4, report §3.5–3.6.
///
/// `bounds` are the screen's overlay view-local bounds; every position is clamped to them.
/// `scale` is the capture's pixels per point; every changed rect is snapped to that pixel grid.
/// Tool routing (drafts, text) and "arrows reset the tool" belong to `EditorReducer`.
public enum SelectionReducer {
    /// Arrow step in points.
    public static let ARROW_STEP: CGFloat = 1
    /// Arrow step in points on key auto-repeat.
    public static let ARROW_REPEAT_STEP: CGFloat = 2

    public static func reduce(
        _ state: SelectionState, _ event: SelectionEvent, bounds: CGRect, scale: CGFloat
    ) -> SelectionState {
        let ctx = Context(bounds: CoordinateSpace.snapped(bounds, scale: scale), scale: scale)
        switch event {
        case let .mouseDown(p, clickCount):
            return mouseDown(state, at: p.clamped(to: ctx.bounds), clickCount: clickCount, ctx)
        case let .mouseDragged(p):
            return dragged(state, to: p.clamped(to: ctx.bounds), ctx)
        case let .mouseUp(p):
            return mouseUp(state, at: p.clamped(to: ctx.bounds), ctx)
        case let .arrow(key, resize, isRepeat):
            return arrow(state, key, resize: resize, isRepeat: isRepeat, ctx)
        case .toggleFullscreen:
            return toggleFullscreen(state, ctx)
        case .clear:
            return SelectionState(displayID: state.displayID)
        }
    }

    // MARK: - Mouse

    private struct Context {
        let bounds: CGRect
        let scale: CGFloat

        func selection(_ r: CGRect) -> Selection {
            Selection(rect: CoordinateSpace.snapped(r, scale: scale))
        }
    }

    /// Handle → resize; inside with odd click count → move, even → toggle full screen;
    /// outside or no selection → start a new selection (the saved full-screen rect is dropped).
    private static func mouseDown(
        _ state: SelectionState, at p: CGPoint, clickCount: Int, _ ctx: Context
    ) -> SelectionState {
        let hit = state.selection?.hitTest(p) ?? .outside
        switch (hit, state.selection) {
        case let (.handle(h), .some(sel)):
            return updated(state, gesture: .resizing(h, original: sel.rect))
        case let (.inside, .some(sel)) where clickCount.isMultiple(of: 2):
            return toggleFullscreen(updated(state, selection: sel, gesture: nil), ctx)
        case let (.inside, .some(sel)):
            return updated(state, gesture: .moving(start: p, original: sel.rect))
        default:
            return SelectionState(
                displayID: state.displayID,
                selection: ctx.selection(CGRect(origin: p, size: .zero)),
                gesture: .creating(anchor: p))
        }
    }

    private static func dragged(_ state: SelectionState, to p: CGPoint, _ ctx: Context) -> SelectionState {
        guard let gesture = state.gesture else { return state }
        let rect: CGRect
        switch gesture {
        case let .creating(anchor):
            rect = CGRect(spanning: anchor, p)
        case let .moving(start, original):
            rect = Selection(rect: original).moved(by: p.offset(from: start), within: ctx.bounds).rect
        case let .resizing(h, original):
            rect = Selection(rect: original).resized(h, to: p, within: ctx.bounds).rect
        }
        return updated(state, selection: ctx.selection(rect), gesture: gesture)
    }

    /// Ends the gesture at `p`. A newly created selection under 2×2 pt is discarded (new).
    private static func mouseUp(_ state: SelectionState, at p: CGPoint, _ ctx: Context) -> SelectionState {
        guard let gesture = state.gesture else { return state }
        let final = dragged(state, to: p, ctx)
        guard case .creating = gesture, let sel = final.selection, isTiny(sel.rect) else {
            return updated(final, selection: final.selection, gesture: nil)
        }
        return SelectionState(displayID: state.displayID)
    }

    private static func isTiny(_ r: CGRect) -> Bool {
        r.width < SelectionMetrics.MIN_SELECTION_SIDE || r.height < SelectionMetrics.MIN_SELECTION_SIDE
    }

    // MARK: - Full screen

    /// If the selection already equals the bounds, restore the saved rect (nil if none was saved);
    /// otherwise save the current rect (possibly nil) and select the bounds.
    private static func toggleFullscreen(_ state: SelectionState, _ ctx: Context) -> SelectionState {
        let isFullscreen = state.selection?.rect == ctx.bounds
        if isFullscreen {
            return SelectionState(
                displayID: state.displayID, selection: state.preFullscreen.map(ctx.selection))
        }
        return SelectionState(
            displayID: state.displayID, selection: Selection(rect: ctx.bounds),
            preFullscreen: state.selection?.rect)
    }

    // MARK: - Arrows

    /// Plain arrows move by the step; Shift+arrows move the right edge (←/→) or the bottom
    /// edge (↑ raises it, ↓ lowers it; Cocoa y-up), clamped to w, h ≥ 0 and to the bounds.
    private static func arrow(
        _ state: SelectionState, _ key: ArrowKey, resize: Bool, isRepeat: Bool, _ ctx: Context
    ) -> SelectionState {
        guard let sel = state.selection else { return state }
        let s = isRepeat ? ARROW_REPEAT_STEP : ARROW_STEP
        let rect = resize ? resizedByArrow(sel.rect, key, step: s, bounds: ctx.bounds)
                          : sel.moved(by: vector(key, step: s), within: ctx.bounds).rect
        return updated(state, selection: ctx.selection(rect), gesture: state.gesture)
    }

    private static func vector(_ key: ArrowKey, step s: CGFloat) -> CGVector {
        switch key {
        case .left: CGVector(dx: -s, dy: 0)
        case .right: CGVector(dx: s, dy: 0)
        case .up: CGVector(dx: 0, dy: s)
        case .down: CGVector(dx: 0, dy: -s)
        }
    }

    private static func resizedByArrow(_ r: CGRect, _ key: ArrowKey, step s: CGFloat, bounds: CGRect) -> CGRect {
        switch key {
        case .left:
            CGRect(minX: r.minX, minY: r.minY, maxX: max(r.minX, r.maxX - s), maxY: r.maxY)
        case .right:
            CGRect(minX: r.minX, minY: r.minY, maxX: min(bounds.maxX, r.maxX + s), maxY: r.maxY)
        case .up:
            CGRect(minX: r.minX, minY: min(r.maxY, r.minY + s), maxX: r.maxX, maxY: r.maxY)
        case .down:
            CGRect(minX: r.minX, minY: max(bounds.minY, r.minY - s), maxX: r.maxX, maxY: r.maxY)
        }
    }

    // MARK: - Helpers

    private static func updated(
        _ state: SelectionState, selection: Selection? = nil, gesture: SelectionGesture?
    ) -> SelectionState {
        SelectionState(
            displayID: state.displayID,
            selection: selection ?? state.selection,
            gesture: gesture,
            preFullscreen: state.preFullscreen)
    }
}
