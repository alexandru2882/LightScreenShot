import CoreGraphics

/// Places the action and tools bars around the selection (plan §4.6, report §4.2).
///
/// All rects are overlay view points, Cocoa y-up. Pure and deterministic; recompute on every
/// selection change and whenever `toolsSize` changes (text-size control shown or hidden).
public enum ToolbarLayout {
    /// Gap between a bar and the selection (report §4.2 `_offset`).
    public static let offset: CGFloat = CoreConstants.TOOLBAR_OFFSET

    /// Horizontal inset of the forced action-bar position (report §4.2 `{screen.x + 40, screen.y}`).
    static let forcedActionInset: CGFloat = 40

    /// Index of the last candidate; also the near-full-screen and fallback candidate.
    static let lastCandidate = 5
    private static let candidates = 0...lastCandidate

    /// Lays out both bars.
    ///
    /// Action bar: first candidate 0–5 fully inside `bounds`; when none fits, candidate 5 forced to
    /// `(bounds.minX + 40, bounds.minY)`. Tools bar: first candidate 0–5 inside `bounds` that does not
    /// intersect the action bar; when none fits, candidate 5 (plan is silent; documented choice).
    /// Near-full-screen rule: when the chosen action frame lies inside the selection, the result is
    /// action candidate 5 (forced if off screen) and tools candidate 5, unconditionally.
    public static func layout(
        selection: CGRect,
        bounds: CGRect,
        actionSize: CGSize,
        toolsSize: CGSize
    ) -> ToolbarFrames {
        let sel = selection.standardized
        let chosen = chooseAction(selection: sel, bounds: bounds, size: actionSize)
        guard sel.contains(chosen) else {
            let tools = chooseTools(selection: sel, bounds: bounds, size: toolsSize, action: chosen)
            return ToolbarFrames(action: chosen, tools: tools)
        }
        let action = forcedCandidate5(selection: sel, bounds: bounds, size: actionSize)
        let tools = toolsCandidate(lastCandidate, selection: sel, size: toolsSize, bounds: bounds, action: action)
        return ToolbarFrames(action: action, tools: tools)
    }

    /// Action candidate `index` (plan §4.6 action table). Indices outside 0–5 give candidate 5.
    static func actionCandidate(_ index: Int, selection sel: CGRect, size: CGSize) -> CGRect {
        let rightAligned = sel.maxX - size.width - offset
        let below = sel.minY - size.height - offset
        let above = sel.maxY + offset
        let inside = sel.minY + offset
        let origin: CGPoint
        switch index {
        case 0: origin = CGPoint(x: rightAligned, y: below)
        case 1: origin = CGPoint(x: rightAligned, y: above)
        case 2: origin = CGPoint(x: rightAligned, y: inside)
        case 3: origin = CGPoint(x: max(0, rightAligned), y: below)
        case 4: origin = CGPoint(x: max(0, rightAligned), y: above)
        default: origin = CGPoint(x: sel.maxX - size.width - 2 * offset, y: inside)
        }
        return CGRect(origin: origin, size: size)
    }

    /// Tools candidate `index` (plan §4.6 tools table). Indices outside 0–5 give candidate 5.
    static func toolsCandidate(
        _ index: Int,
        selection sel: CGRect,
        size: CGSize,
        bounds: CGRect,
        action: CGRect
    ) -> CGRect {
        let right = sel.maxX + offset
        let left = sel.minX - size.width - offset
        let insideRight = sel.maxX - size.width - offset
        let bottom = sel.minY + offset
        let topLimit = bounds.maxY - size.height
        let clampedBottom = min(max(bottom, bounds.minY), topLimit)
        let origin: CGPoint
        switch index {
        case 0: origin = CGPoint(x: right, y: bottom)
        case 1: origin = CGPoint(x: left, y: bottom)
        case 2: origin = CGPoint(x: insideRight, y: bottom)
        case 3: origin = CGPoint(x: right, y: clampedBottom)
        case 4: origin = CGPoint(x: left, y: clampedBottom)
        default: origin = CGPoint(x: insideRight, y: min(max(action.maxY + offset, bottom), topLimit))
        }
        return CGRect(origin: origin, size: size)
    }

    private static func chooseAction(selection sel: CGRect, bounds: CGRect, size: CGSize) -> CGRect {
        let fitting = candidates.lazy
            .map { actionCandidate($0, selection: sel, size: size) }
            .first { bounds.contains($0) }
        return fitting ?? forcedCandidate5(selection: sel, bounds: bounds, size: size)
    }

    private static func forcedCandidate5(selection sel: CGRect, bounds: CGRect, size: CGSize) -> CGRect {
        let candidate = actionCandidate(lastCandidate, selection: sel, size: size)
        guard !bounds.contains(candidate) else { return candidate }
        let forced = CGPoint(x: bounds.minX + forcedActionInset, y: bounds.minY)
        return CGRect(origin: forced, size: size)
    }

    private static func chooseTools(selection sel: CGRect, bounds: CGRect, size: CGSize, action: CGRect) -> CGRect {
        let frames = candidates.lazy.map {
            toolsCandidate($0, selection: sel, size: size, bounds: bounds, action: action)
        }
        let fitting = frames.first { bounds.contains($0) && !$0.intersects(action) }
        return fitting ?? toolsCandidate(lastCandidate, selection: sel, size: size, bounds: bounds, action: action)
    }
}
