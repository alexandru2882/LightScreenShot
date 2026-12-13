import CoreGraphics
import Testing
@testable import Core

@Suite struct ToolbarLayoutTests {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    /// Print, Copy, Save, Close at a 30 pt pitch, 29 pt high.
    private let actionSize = CGSize(width: 120, height: 29)
    /// Nine buttons at a 25 pt pitch, 29 pt wide.
    private let toolsSize = CGSize(width: 29, height: 225)
    /// Same bar with the text-size control shown.
    private let toolsWithTextSize = CGSize(width: 29, height: 275)

    private func layout(_ sel: CGRect, bounds: CGRect? = nil, tools: CGSize? = nil) -> ToolbarFrames {
        ToolbarLayout.layout(
            selection: sel, bounds: bounds ?? screen, actionSize: actionSize, toolsSize: tools ?? toolsSize)
    }

    private func action(_ x: CGFloat, _ y: CGFloat) -> CGRect {
        CGRect(origin: CGPoint(x: x, y: y), size: actionSize)
    }

    private func tools(_ x: CGFloat, _ y: CGFloat, size: CGSize? = nil) -> CGRect {
        CGRect(origin: CGPoint(x: x, y: y), size: size ?? toolsSize)
    }

    @Test func offsetIsFive() {
        #expect(ToolbarLayout.offset == 5)
        #expect(ToolbarLayout.offset == CoreConstants.TOOLBAR_OFFSET)
    }

    @Test func actionCandidateFormulas() {
        let sel = CGRect(x: 20, y: 300, width: 80, height: 200)
        let expected: [CGRect] = [
            action(-25, 266), action(-25, 505), action(-25, 305),
            action(0, 266), action(0, 505), action(-30, 305),
        ]
        for (index, rect) in expected.enumerated() {
            #expect(ToolbarLayout.actionCandidate(index, selection: sel, size: actionSize) == rect)
        }
    }

    @Test func actionBarCandidatesInOrder() {
        // 0: below, right-aligned.
        #expect(layout(CGRect(x: 500, y: 300, width: 400, height: 300)).action == action(775, 266))
        // 1: above, right-aligned (no room below).
        #expect(layout(CGRect(x: 500, y: 10, width: 400, height: 300)).action == action(775, 315))
        // 2: inside bottom-right (no room above or below); narrower than the bar, so not inside the selection.
        #expect(layout(CGRect(x: 500, y: 10, width: 100, height: 880)).action == action(475, 15))
        // 3: below, x clamped to 0.
        #expect(layout(CGRect(x: 0, y: 300, width: 100, height: 300)).action == action(0, 266))
        // 4: above, x clamped to 0.
        #expect(layout(CGRect(x: 0, y: 10, width: 100, height: 300)).action == action(0, 315))
        // 5: inside, unclamped, off screen -> forced to (bounds.minX + 40, bounds.minY).
        #expect(layout(CGRect(x: 0, y: 10, width: 100, height: 880)).action == action(40, 0))
    }

    @Test func candidate5IsMaxXMinusWidthMinus10Unclamped() {
        let sel = CGRect(x: 0, y: 100, width: 50, height: 100)
        #expect(ToolbarLayout.actionCandidate(5, selection: sel, size: actionSize) == action(-80, 105))
        // Through the near-full-screen rule on a full-screen selection.
        #expect(layout(screen).action == action(1310, 5))
        // Forced position follows a non-zero screen origin.
        let shifted = CGRect(x: 200, y: 50, width: 1440, height: 900)
        #expect(layout(CGRect(x: 200, y: 60, width: 100, height: 880), bounds: shifted).action == action(240, 50))
    }

    @Test func outOfRangeCandidateIndexFallsBackToCandidate5() {
        let sel = CGRect(x: 500, y: 300, width: 400, height: 300)
        #expect(ToolbarLayout.actionCandidate(99, selection: sel, size: actionSize)
            == ToolbarLayout.actionCandidate(5, selection: sel, size: actionSize))
        let act = action(775, 266)
        #expect(ToolbarLayout.toolsCandidate(-1, selection: sel, size: toolsSize, bounds: screen, action: act)
            == ToolbarLayout.toolsCandidate(5, selection: sel, size: toolsSize, bounds: screen, action: act))
    }

    @Test func toolsBarRightThenLeftThenInside() {
        // 0: right of the selection, bottom-aligned.
        #expect(layout(CGRect(x: 500, y: 300, width: 400, height: 300)).tools == tools(905, 305))
        // 1: left (no room on the right).
        #expect(layout(CGRect(x: 1000, y: 300, width: 440, height: 300)).tools == tools(966, 305))
        // 2: inside the right edge (no room on either side).
        #expect(layout(CGRect(x: 0, y: 300, width: 1440, height: 300)).tools == tools(1406, 305))
        // 3: right, y clamped to the screen top.
        #expect(layout(CGRect(x: 500, y: 800, width: 400, height: 90)).tools == tools(905, 675))
        // 4: left, y clamped.
        #expect(layout(CGRect(x: 1100, y: 800, width: 340, height: 90)).tools == tools(1066, 675))
        // 5: inside, above the action bar, clamped to the screen top.
        #expect(layout(CGRect(x: 0, y: 675, width: 1440, height: 225)).tools == tools(1406, 675))
    }

    @Test func toolsFallBackToCandidate5WhenNothingFits() {
        // Full-width strip at the top: every tools candidate is off screen or hits the action bar.
        let frames = layout(CGRect(x: 0, y: 800, width: 1440, height: 90))
        #expect(frames.action == action(1315, 766))
        #expect(frames.tools == tools(1406, 675))
    }

    @Test func nearFullscreenSelectionPlacesBarsInside() {
        let full = layout(screen)
        #expect(full.action == action(1310, 5))
        #expect(full.tools == tools(1406, 39))
        let near = layout(CGRect(x: 20, y: 10, width: 1400, height: 880))
        #expect(near.action == action(1290, 15))
        #expect(near.tools == tools(1386, 49))
        #expect(!near.action.intersects(near.tools))
    }

    @Test func relayoutWhenTextSizeControlToggles() {
        let sel = CGRect(x: 500, y: 630, width: 400, height: 200)
        let without = layout(sel)
        let with = layout(sel, tools: toolsWithTextSize)
        #expect(without.tools == tools(905, 635))
        #expect(with.tools == tools(905, 625, size: toolsWithTextSize))
        #expect(without != with)
        #expect(without.action == with.action)
    }
}
