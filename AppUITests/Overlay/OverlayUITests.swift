import XCTest

/// M1–M4 overlay flows (plan §5). Global hotkey is not UI-tested; capture starts via `-UITestStartCapture`.
final class OverlayUITests: OverlayUITestCase {
    @MainActor
    func testEscCancelsAndClosesAllOverlays() {
        let overlay = launchIntoOverlay()
        overlay.typeKey(.escape, modifierFlags: [])
        let overlays = app.groups.matching(identifier: Self.OVERLAY_ID)
        XCTAssertTrue(waitUntil { overlays.count == 0 }, "an overlay is still open on some screen")
    }
}

final class SelectionUITests: OverlayUITestCase {
    @MainActor
    func testDragCreatesSelectionAndBadgeShowsSize() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        let badge = overlay.value as? String ?? ""
        XCTAssertTrue(badge.range(of: Self.BADGE_PATTERN, options: .regularExpression) != nil, "badge: \(badge)")
    }

    @MainActor
    func testDoubleClickSelectsFullScreen() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        overlay.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.45)).doubleClick()
        let screen = overlay.frame
        XCTAssertTrue(waitUntil { self.selectionFrame().size.width >= screen.width - Self.FRAME_ACCURACY })
        let selection = selectionFrame()
        XCTAssertEqual(selection.minX, screen.minX, accuracy: Self.FRAME_ACCURACY)
        XCTAssertEqual(selection.minY, screen.minY, accuracy: Self.FRAME_ACCURACY)
        XCTAssertEqual(selection.width, screen.width, accuracy: Self.FRAME_ACCURACY)
        XCTAssertEqual(selection.height, screen.height, accuracy: Self.FRAME_ACCURACY)
    }

    @MainActor
    func testCmdAToggles() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        let before = overlay.value as? String
        overlay.typeKey("a", modifierFlags: .command)
        XCTAssertNotEqual(overlay.value as? String, before)
        overlay.typeKey("a", modifierFlags: .command)
        XCTAssertEqual(overlay.value as? String, before)
    }

    @MainActor
    func testArrowKeysMoveSelection() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        let before = selectionFrame()

        overlay.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { self.selectionFrame().minX > before.minX }, "plain arrow moves the selection")
        let moved = selectionFrame()
        XCTAssertEqual(moved.size, before.size, "plain arrows move without resizing")

        overlay.typeKey(.rightArrow, modifierFlags: .shift)
        XCTAssertTrue(waitUntil { self.selectionFrame().width > moved.width }, "Shift+arrow resizes")
        XCTAssertEqual(selectionFrame().minX, moved.minX, accuracy: Self.FRAME_ACCURACY)
    }
}

final class ToolbarUITests: OverlayUITestCase {
    /// Hiding the bars while the mouse is down is covered by `ToolbarControllerTests`
    /// (`toolbarsAppearAfterSelectionAndHideDuringDrag`): an XCUITest drag cannot be paused mid-way.
    @MainActor
    func testToolbarsAppearAfterSelection() {
        let overlay = launchIntoOverlay()
        XCTAssertFalse(button("overlay.action.copy").exists)
        selectArea(overlay)
        XCTAssertTrue(button("overlay.action.copy").waitForExistence(timeout: Self.SHORT_TIMEOUT))
        XCTAssertTrue(button("overlay.tool.pencil").exists)
    }

    @MainActor
    func testPressOnOneButtonReleaseOnAnotherFiresNothing() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        let close = button("overlay.action.close")
        let save = button("overlay.action.save")
        XCTAssertTrue(close.waitForExistence(timeout: Self.SHORT_TIMEOUT))
        close.press(forDuration: Self.DRAG_PRESS, thenDragTo: save)
        XCTAssertTrue(noModalAppears(), "release on Save must not open the save panel (NR-5)")
        XCTAssertTrue(overlay.exists, "release on another button must not close the overlay (NR-5)")
    }
}

final class DrawingUITests: OverlayUITestCase {
    /// M4 acceptance: undo restores the exact pre-stroke pixels (compared through Copy output).
    @MainActor
    func testDrawArrowThenUndoRestoresImage() throws {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        let original = try XCTUnwrap(copySelectionPixels(overlay), "no image copied before the stroke")

        let again = recapture()
        selectArea(again)
        button("overlay.tool.arrow").click()
        drag(again, from: CGVector(dx: 0.35, dy: 0.35), to: CGVector(dx: 0.5, dy: 0.5))
        let undo = button("overlay.tool.undo")
        XCTAssertTrue(waitUntil { undo.isEnabled }, "the stroke was not drawn")
        again.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitUntil { !undo.isEnabled })
        let restored = try XCTUnwrap(copySelectionPixels(again), "no image copied after undo")

        XCTAssertEqual(restored, original, "undo must restore the exact pre-stroke pixels")
    }

    @MainActor
    func testRedoReappliesStroke() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        button("overlay.tool.rectangle").click()
        drag(overlay, from: CGVector(dx: 0.35, dy: 0.35), to: CGVector(dx: 0.5, dy: 0.5))
        overlay.typeKey("z", modifierFlags: .command)
        XCTAssertFalse(button("overlay.tool.undo").isEnabled)
        overlay.typeKey("z", modifierFlags: [.command, .shift])
        XCTAssertTrue(button("overlay.tool.undo").isEnabled)
    }

    @MainActor
    func testTextToolTypeEscCommits() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        button("overlay.tool.text").click()
        overlay.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)).click()
        let box = app.textViews["overlay.textBox"].firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: Self.SHORT_TIMEOUT))
        box.typeText("Hello")
        box.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(waitForDisappearance(box))
        XCTAssertTrue(overlay.exists, "first Esc commits and deselects; it does not cancel")
        XCTAssertTrue(button("overlay.tool.undo").isEnabled)
    }
}
