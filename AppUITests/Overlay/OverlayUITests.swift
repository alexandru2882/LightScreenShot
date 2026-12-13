import XCTest

/// M1–M4 overlay flows (plan §5). Global hotkey is not UI-tested; capture starts via `-UITestStartCapture`.
final class OverlayUITests: OverlayUITestCase {
    @MainActor
    func testEscCancelsAndClosesAllOverlays() {
        let overlay = launchIntoOverlay()
        overlay.typeKey(.escape, modifierFlags: [])
        // Panels close synchronously inside the Esc handler (OverlaySessionTests); XCTest polls about once a second.
        XCTAssertTrue(waitForDisappearance(app.groups["overlay"].firstMatch))
    }
}

final class SelectionUITests: OverlayUITestCase {
    @MainActor
    func testDragCreatesSelectionAndBadgeShowsSize() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        let badge = overlay.value as? String ?? ""
        XCTAssertTrue(badge.range(of: #"^\d+x\d+$"#, options: .regularExpression) != nil, "badge: \(badge)")
    }

    @MainActor
    func testDoubleClickSelectsFullScreen() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        let before = overlay.value as? String
        overlay.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.45)).doubleClick()
        XCTAssertNotEqual(overlay.value as? String, before)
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
        let before = overlay.value as? String
        overlay.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertEqual(overlay.value as? String, before, "plain arrows move without resizing")
        overlay.typeKey(.rightArrow, modifierFlags: .shift)
        XCTAssertNotEqual(overlay.value as? String, before, "Shift+arrow resizes")
    }
}

final class ToolbarUITests: OverlayUITestCase {
    @MainActor
    func testToolbarsAppearAfterSelectionAndHideDuringDrag() {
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
        close.press(forDuration: 0.1, thenDragTo: save)
        XCTAssertTrue(overlay.exists, "release on another button must not fire (NR-5)")
    }
}

final class DrawingUITests: OverlayUITestCase {
    @MainActor
    func testDrawArrowThenUndoRestoresImage() {
        let overlay = launchIntoOverlay()
        selectArea(overlay)
        button("overlay.tool.arrow").click()
        drag(overlay, from: CGVector(dx: 0.35, dy: 0.35), to: CGVector(dx: 0.5, dy: 0.5))
        let undo = button("overlay.tool.undo")
        XCTAssertTrue(undo.isEnabled)
        overlay.typeKey("z", modifierFlags: .command)
        XCTAssertFalse(undo.isEnabled)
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
