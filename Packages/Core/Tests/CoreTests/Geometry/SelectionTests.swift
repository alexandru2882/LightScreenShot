import CoreGraphics
import Testing
@testable import Core

@Suite struct SelectionTests {
    static let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)
    static let rect = CGRect(x: 100, y: 100, width: 200, height: 100)
    static let selection = Selection(rect: rect)

    static func idle() -> SelectionState { SelectionState(displayID: 7) }

    static func state(_ rect: CGRect?, pre: CGRect? = nil) -> SelectionState {
        SelectionState(displayID: 7, selection: rect.map(Selection.init(rect:)), preFullscreen: pre)
    }

    static func run(_ events: [SelectionEvent], from start: SelectionState, scale: CGFloat = 1) -> SelectionState {
        events.reduce(start) { SelectionReducer.reduce($0, $1, bounds: bounds, scale: scale) }
    }

    // MARK: - Drag

    @Test(arguments: [
        (CGPoint(x: 10, y: 10), CGPoint(x: 110, y: 60)),
        (CGPoint(x: 110, y: 60), CGPoint(x: 10, y: 10)),
        (CGPoint(x: 110, y: 10), CGPoint(x: 10, y: 60)),
        (CGPoint(x: 10, y: 60), CGPoint(x: 110, y: 10)),
    ])
    func dragNormalizesRectInAnyDirection(_ from: CGPoint, _ to: CGPoint) {
        let mid = Self.run([.mouseDown(from, clickCount: 1), .mouseDragged(to)], from: Self.idle())
        #expect(mid.selection?.rect == CGRect(x: 10, y: 10, width: 100, height: 50))
        #expect(mid.gesture == .creating(anchor: from))
        let end = SelectionReducer.reduce(mid, .mouseUp(to), bounds: Self.bounds, scale: 1)
        #expect(end.selection?.rect == CGRect(x: 10, y: 10, width: 100, height: 50))
        #expect(end.gesture == nil)
    }

    @Test func dragClampsToBoundsAndSnaps() {
        let end = Self.run(
            [.mouseDown(CGPoint(x: 900.3, y: 700.2), clickCount: 1),
             .mouseDragged(CGPoint(x: 2000, y: -50)),
             .mouseUp(CGPoint(x: 2000, y: -50))],
            from: Self.idle())
        #expect(end.selection?.rect == CGRect(x: 900, y: 0, width: 100, height: 700))
    }

    @Test func dragAtScaleTwoSnapsToHalfPoints() {
        let end = Self.run(
            [.mouseDown(CGPoint(x: 10.3, y: 10.3), clickCount: 1), .mouseUp(CGPoint(x: 20.8, y: 20.8))],
            from: Self.idle(), scale: 2)
        #expect(end.selection?.rect == CGRect(x: 10.5, y: 10.5, width: 10.5, height: 10.5))
    }

    @Test func mouseDownOutsideStartsNewSelectionAndClearsPreFullscreen() {
        let s = SelectionReducer.reduce(
            Self.state(Self.rect, pre: CGRect(x: 1, y: 1, width: 5, height: 5)),
            .mouseDown(CGPoint(x: 500, y: 500), clickCount: 1), bounds: Self.bounds, scale: 1)
        #expect(s.selection?.rect == CGRect(x: 500, y: 500, width: 0, height: 0))
        #expect(s.gesture == .creating(anchor: CGPoint(x: 500, y: 500)))
        #expect(s.preFullscreen == nil)
        #expect(s.displayID == 7)
    }

    // MARK: - Hit testing

    @Test(arguments: [
        (CGPoint(x: 100, y: 100), SelectionHit.handle(.bottomLeft)),
        (CGPoint(x: 200, y: 100), .handle(.bottom)),
        (CGPoint(x: 300, y: 100), .handle(.bottomRight)),
        (CGPoint(x: 300, y: 150), .handle(.right)),
        (CGPoint(x: 300, y: 200), .handle(.topRight)),
        (CGPoint(x: 200, y: 200), .handle(.top)),
        (CGPoint(x: 100, y: 200), .handle(.topLeft)),
        (CGPoint(x: 100, y: 150), .handle(.left)),
        (CGPoint(x: 93.5, y: 93.5), .handle(.bottomLeft)),       // 3 + 4 tolerance
        (CGPoint(x: 92.5, y: 100), .outside),
        (CGPoint(x: 306.5, y: 206.5), .handle(.topRight)),
        (CGPoint(x: 150, y: 150), .inside),
        (CGPoint(x: 150, y: 101), .inside),
        (CGPoint(x: 50, y: 50), .outside),
        (CGPoint(x: 400, y: 150), .outside),
    ])
    func hitTestReturnsHandleForCornersAndEdgeMidpoints(_ p: CGPoint, _ expected: SelectionHit) {
        #expect(Self.selection.hitTest(p) == expected)
    }

    @Test func hitTestHonoursCustomTolerance() {
        #expect(Self.selection.hitTest(CGPoint(x: 90, y: 100), tolerance: 8) == .handle(.bottomLeft))
        #expect(Self.selection.hitTest(CGPoint(x: 96, y: 100), tolerance: 0) == .outside)
    }

    @Test func handleRectsAreCentredOnCornersAndMidpoints() {
        let rects = Self.selection.handleRects()
        #expect(rects.count == Handle.allCases.count)
        #expect(rects[.bottomLeft] == CGRect(x: 97, y: 97, width: 6, height: 6))
        #expect(rects[.top] == CGRect(x: 197, y: 197, width: 6, height: 6))
        #expect(rects[.right] == CGRect(x: 297, y: 147, width: 6, height: 6))
        #expect(Self.selection.handleRects(side: 10)[.topRight] == CGRect(x: 295, y: 195, width: 10, height: 10))
    }

    // MARK: - Resize

    @Test(arguments: [
        (Handle.bottomLeft, CGPoint(x: 50, y: 60), CGRect(x: 50, y: 60, width: 250, height: 140)),
        (.bottom, CGPoint(x: 999, y: 60), CGRect(x: 100, y: 60, width: 200, height: 140)),
        (.bottomRight, CGPoint(x: 400, y: 60), CGRect(x: 100, y: 60, width: 300, height: 140)),
        (.right, CGPoint(x: 400, y: 0), CGRect(x: 100, y: 100, width: 300, height: 100)),
        (.topRight, CGPoint(x: 400, y: 300), CGRect(x: 100, y: 100, width: 300, height: 200)),
        (.top, CGPoint(x: 0, y: 300), CGRect(x: 100, y: 100, width: 200, height: 200)),
        (.topLeft, CGPoint(x: 50, y: 300), CGRect(x: 50, y: 100, width: 250, height: 200)),
        (.left, CGPoint(x: 50, y: 999), CGRect(x: 50, y: 100, width: 250, height: 100)),
        // past the opposite edge: normalised
        (.left, CGPoint(x: 350, y: 150), CGRect(x: 300, y: 100, width: 50, height: 100)),
        (.top, CGPoint(x: 150, y: 50), CGRect(x: 100, y: 50, width: 200, height: 50)),
        // clamped to bounds
        (.topRight, CGPoint(x: 5000, y: 5000), CGRect(x: 100, y: 100, width: 900, height: 700)),
        (.bottomLeft, CGPoint(x: -50, y: -50), CGRect(x: 0, y: 0, width: 300, height: 200)),
    ])
    func resizeFromEachHandleKeepsOppositeEdgeFixed(_ h: Handle, _ p: CGPoint, _ expected: CGRect) {
        #expect(Self.selection.resized(h, to: p, within: Self.bounds).rect == expected)
    }

    @Test func resizeGestureUsesOriginalRect() {
        let end = Self.run(
            [.mouseDown(CGPoint(x: 300, y: 150), clickCount: 1),
             .mouseDragged(CGPoint(x: 50, y: 150)),
             .mouseDragged(CGPoint(x: 400, y: 150)),
             .mouseUp(CGPoint(x: 400, y: 150))],
            from: Self.state(Self.rect))
        #expect(end.selection?.rect == CGRect(x: 100, y: 100, width: 300, height: 100))
        #expect(end.gesture == nil)
    }

    @Test func mouseDownOnHandleStartsResizing() {
        let s = SelectionReducer.reduce(
            Self.state(Self.rect), .mouseDown(CGPoint(x: 100, y: 200), clickCount: 1),
            bounds: Self.bounds, scale: 1)
        #expect(s.gesture == .resizing(.topLeft, original: Self.rect))
    }

    // MARK: - Move

    @Test(arguments: [
        (CGVector(dx: 10, dy: -20), CGRect(x: 110, y: 80, width: 200, height: 100)),
        (CGVector(dx: -500, dy: 0), CGRect(x: 0, y: 100, width: 200, height: 100)),
        (CGVector(dx: 5000, dy: 5000), CGRect(x: 800, y: 700, width: 200, height: 100)),
        (CGVector(dx: 0, dy: -150), CGRect(x: 100, y: 0, width: 200, height: 100)),
    ])
    func moveClampsToScreenBounds(_ d: CGVector, _ expected: CGRect) {
        #expect(Self.selection.moved(by: d, within: Self.bounds).rect == expected)
    }

    @Test func moveLargerThanBoundsPinsToOrigin() {
        let big = Selection(rect: CGRect(x: 10, y: 10, width: 2000, height: 2000))
        #expect(big.moved(by: CGVector(dx: 5, dy: 5), within: Self.bounds).rect.origin == .zero)
    }

    @Test func moveGestureFollowsMouseAndClamps() {
        let mid = Self.run(
            [.mouseDown(CGPoint(x: 150, y: 150), clickCount: 1), .mouseDragged(CGPoint(x: 160, y: 140))],
            from: Self.state(Self.rect))
        #expect(mid.gesture == .moving(start: CGPoint(x: 150, y: 150), original: Self.rect))
        #expect(mid.selection?.rect == CGRect(x: 110, y: 90, width: 200, height: 100))
        let end = Self.run([.mouseDragged(CGPoint(x: 5000, y: 150)), .mouseUp(CGPoint(x: 5000, y: 150))], from: mid)
        #expect(end.selection?.rect == CGRect(x: 800, y: 100, width: 200, height: 100))
        #expect(end.gesture == nil)
    }

    @Test func tripleClickInsideMoves() {
        let s = SelectionReducer.reduce(
            Self.state(Self.rect), .mouseDown(CGPoint(x: 150, y: 150), clickCount: 3),
            bounds: Self.bounds, scale: 1)
        #expect(s.gesture == .moving(start: CGPoint(x: 150, y: 150), original: Self.rect))
    }

    @Test func dragAndUpWithoutGestureAreIgnored() {
        let start = Self.state(Self.rect)
        #expect(Self.run([.mouseDragged(CGPoint(x: 1, y: 1)), .mouseUp(CGPoint(x: 1, y: 1))], from: start) == start)
    }

    // MARK: - Arrows

    @Test(arguments: [
        (ArrowKey.left, false, CGRect(x: 99, y: 100, width: 200, height: 100)),
        (.left, true, CGRect(x: 98, y: 100, width: 200, height: 100)),
        (.right, false, CGRect(x: 101, y: 100, width: 200, height: 100)),
        (.right, true, CGRect(x: 102, y: 100, width: 200, height: 100)),
        (.up, false, CGRect(x: 100, y: 101, width: 200, height: 100)),
        (.up, true, CGRect(x: 100, y: 102, width: 200, height: 100)),
        (.down, false, CGRect(x: 100, y: 99, width: 200, height: 100)),
        (.down, true, CGRect(x: 100, y: 98, width: 200, height: 100)),
    ])
    func arrowMoves1ptAnd2ptOnRepeat(_ key: ArrowKey, _ isRepeat: Bool, _ expected: CGRect) {
        let s = Self.run([.arrow(key, resize: false, isRepeat: isRepeat)], from: Self.state(Self.rect))
        #expect(s.selection?.rect == expected)
    }

    @Test func arrowMoveClampsToBounds() {
        let corner = CGRect(x: 0, y: 0, width: 10, height: 10)
        let s = Self.run(
            [.arrow(.left, resize: false, isRepeat: true), .arrow(.down, resize: false, isRepeat: false)],
            from: Self.state(corner))
        #expect(s.selection?.rect == corner)
    }

    @Test(arguments: [
        (ArrowKey.left, false, CGRect(x: 100, y: 100, width: 199, height: 100)),
        (.left, true, CGRect(x: 100, y: 100, width: 198, height: 100)),
        (.right, false, CGRect(x: 100, y: 100, width: 201, height: 100)),
        (.right, true, CGRect(x: 100, y: 100, width: 202, height: 100)),
        (.up, false, CGRect(x: 100, y: 101, width: 200, height: 99)),
        (.up, true, CGRect(x: 100, y: 102, width: 200, height: 98)),
        (.down, false, CGRect(x: 100, y: 99, width: 200, height: 101)),
        (.down, true, CGRect(x: 100, y: 98, width: 200, height: 102)),
    ])
    func shiftArrowsResizeFromRightBottomEdge1ptAnd2ptOnRepeat(_ key: ArrowKey, _ isRepeat: Bool, _ expected: CGRect) {
        let s = Self.run([.arrow(key, resize: true, isRepeat: isRepeat)], from: Self.state(Self.rect))
        #expect(s.selection?.rect == expected)
    }

    @Test(arguments: [
        (ArrowKey.left, CGRect(x: 5, y: 5, width: 1, height: 1), CGRect(x: 5, y: 5, width: 0, height: 1)),
        (.up, CGRect(x: 5, y: 5, width: 1, height: 1), CGRect(x: 5, y: 6, width: 1, height: 0)),
        (.right, CGRect(x: 990, y: 5, width: 9, height: 1), CGRect(x: 990, y: 5, width: 10, height: 1)),
        (.down, CGRect(x: 5, y: 1, width: 1, height: 1), CGRect(x: 5, y: 0, width: 1, height: 2)),
    ])
    func shiftArrowsClampSizeAndBounds(_ key: ArrowKey, _ start: CGRect, _ expected: CGRect) {
        let s = Self.run([.arrow(key, resize: true, isRepeat: true)], from: Self.state(start))
        #expect(s.selection?.rect == expected)
    }

    @Test func arrowsWithoutSelectionDoNothing() {
        #expect(Self.run([.arrow(.left, resize: false, isRepeat: false)], from: Self.idle()) == Self.idle())
    }

    // MARK: - Full screen, clear, tiny click

    @Test func toggleFullscreenSavesAndRestoresPreviousRect() {
        let full = Self.run([.toggleFullscreen], from: Self.state(Self.rect))
        #expect(full.selection?.rect == Self.bounds)
        #expect(full.preFullscreen == Self.rect)
        let back = Self.run([.toggleFullscreen], from: full)
        #expect(back.selection?.rect == Self.rect)
        #expect(back.preFullscreen == nil)
    }

    @Test func doubleClickInsideTogglesFullscreen() {
        let p = CGPoint(x: 150, y: 150)
        let full = Self.run([.mouseDown(p, clickCount: 2), .mouseUp(p)], from: Self.state(Self.rect))
        #expect(full.selection?.rect == Self.bounds)
        #expect(full.gesture == nil)
        let back = Self.run([.mouseDown(p, clickCount: 2), .mouseUp(p)], from: full)
        #expect(back.selection?.rect == Self.rect)
    }

    @Test func toggleFullscreenWithoutSelectionTogglesBackToNone() {
        let full = Self.run([.toggleFullscreen], from: Self.idle())
        #expect(full.selection?.rect == Self.bounds)
        #expect(full.preFullscreen == nil)
        #expect(Self.run([.toggleFullscreen], from: full).selection == nil)
    }

    @Test func clearRemovesSelectionGestureAndSavedRect() {
        let s = Self.run([.clear], from: Self.state(Self.rect, pre: Self.bounds))
        #expect(s == Self.idle())
    }

    @Test(arguments: [
        CGPoint(x: 500, y: 500),
        CGPoint(x: 501.4, y: 501.4),
        CGPoint(x: 600, y: 501),
        CGPoint(x: 501, y: 600),
    ])
    func tinyClickSelectionReturnsToIdle(_ upAt: CGPoint) {
        let s = Self.run(
            [.mouseDown(CGPoint(x: 500, y: 500), clickCount: 1), .mouseUp(upAt)],
            from: Self.state(Self.rect))
        #expect(s.selection == nil)
        #expect(s.gesture == nil)
    }

    @Test func twoByTwoSelectionIsKept() {
        let s = Self.run(
            [.mouseDown(CGPoint(x: 500, y: 500), clickCount: 1), .mouseUp(CGPoint(x: 502, y: 502))],
            from: Self.idle())
        #expect(s.selection?.rect == CGRect(x: 500, y: 500, width: 2, height: 2))
    }

    @Test func handleMetricsMatchPlan() {
        #expect(SelectionMetrics.HANDLE_SIDE == 6)
        #expect(SelectionMetrics.HIT_TOLERANCE == 4)
        #expect(SelectionMetrics.MIN_SELECTION_SIDE == 2)
    }
}
