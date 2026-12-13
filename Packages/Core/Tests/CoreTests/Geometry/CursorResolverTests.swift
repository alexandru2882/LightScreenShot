import CoreGraphics
import Testing
@testable import Core

@Suite struct CursorResolverTests {
    static let selection = Selection(rect: CGRect(x: 100, y: 100, width: 200, height: 100))

    @Test(arguments: [
        (CGPoint(x: 100, y: 100), CursorKind.crosshair),       // bottomLeft corner
        (CGPoint(x: 300, y: 100), .crosshair),                 // bottomRight corner
        (CGPoint(x: 300, y: 200), .crosshair),                 // topRight corner
        (CGPoint(x: 100, y: 200), .crosshair),                 // topLeft corner
        (CGPoint(x: 100, y: 150), .resizeLeftRight),           // left edge
        (CGPoint(x: 300, y: 150), .resizeLeftRight),           // right edge
        (CGPoint(x: 200, y: 200), .resizeUpDown),              // top edge
        (CGPoint(x: 200, y: 100), .resizeUpDown),              // bottom edge
        (CGPoint(x: 150, y: 150), .openHand),                  // inside
        (CGPoint(x: 20, y: 20), .crosshair),                   // outside
    ])
    func cursorForEachHitRegion(_ p: CGPoint, _ expected: CursorKind) {
        #expect(CursorResolver.cursor(at: p, selection: Self.selection, gesture: nil, tool: nil) == expected)
    }

    @Test func crosshairWithoutSelection() {
        #expect(CursorResolver.cursor(at: .zero, selection: nil, gesture: nil, tool: nil) == .crosshair)
    }

    @Test(arguments: [
        (SelectionGesture.moving(start: .zero, original: .zero), CursorKind.closedHand),
        (.creating(anchor: .zero), .crosshair),
        (.resizing(.left, original: .zero), .resizeLeftRight),
        (.resizing(.top, original: .zero), .resizeUpDown),
        (.resizing(.topRight, original: .zero), .crosshair),
    ])
    func gestureOverridesHitRegion(_ gesture: SelectionGesture, _ expected: CursorKind) {
        let p = CGPoint(x: 150, y: 150)
        #expect(CursorResolver.cursor(at: p, selection: Self.selection, gesture: gesture, tool: nil) == expected)
    }

    @Test(arguments: [Tool.pencil, .line, .arrow, .ellipse, .rectangle, .marker])
    func drawingToolsUseBrush(_ tool: Tool) {
        let p = CGPoint(x: 150, y: 150)
        #expect(CursorResolver.cursor(at: p, selection: Self.selection, gesture: nil, tool: tool) == .brush)
    }

    @Test func textToolUsesCrosshairAwayFromBox() {
        let p = CGPoint(x: 150, y: 150)
        #expect(CursorResolver.cursor(at: p, selection: Self.selection, gesture: nil, tool: .text) == .crosshair)
    }

    /// Plan §4.8: the 6 pt margin shows the open hand; dragging it moves the box (closed hand).
    @Test func textToolShowsOpenHandHoveringBoxMargin() {
        let p = CGPoint(x: 150, y: 150)
        #expect(
            CursorResolver.cursor(
                at: p, selection: Self.selection, gesture: nil, tool: .text, isOverTextBox: true) == .openHand)
    }

    @Test(arguments: [false, true])
    func textToolShowsClosedHandWhileDraggingBox(_ isOverTextBox: Bool) {
        let p = CGPoint(x: 150, y: 150)
        #expect(
            CursorResolver.cursor(
                at: p, selection: Self.selection, gesture: nil, tool: .text,
                isOverTextBox: isOverTextBox, isDraggingTextBox: true) == .closedHand)
    }
}
