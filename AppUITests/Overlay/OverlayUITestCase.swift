import AppKit
import XCTest

/// Launches the app with the fake capture and an immediate capture (plan §6.3) and finds the overlay.
/// Needs `AppEnvironment.live` to wire `CaptureCoordinator.live(options:...)` into the capture slot.
class OverlayUITestCase: XCTestCase {
    static let TIMEOUT: TimeInterval = 10
    static let SHORT_TIMEOUT: TimeInterval = 2
    /// How long a "nothing happens" check waits before concluding nothing happened.
    static let NEGATIVE_WAIT: TimeInterval = 2
    /// Press before dragging; very short presses can reach the non-activating panel as a click.
    static let DRAG_PRESS: TimeInterval = 0.1
    /// Frame comparisons allow for point rounding in accessibility frames.
    static let FRAME_ACCURACY: CGFloat = 1
    static let LAUNCH_ARGUMENTS = [
        "-UITestFakeCapture", "-UITestPermission", "granted", "-UITestResetDefaults", "-UITestStartCapture",
        "-UITestStubLoginItem",
    ]
    static let OVERLAY_ID = "overlay"
    static let SELECTION_ID = "overlay.selection"
    static let BADGE_PATTERN = "^[0-9]+x[0-9]+$"
    static let STATUS_MENU_CAPTURE_ID = "statusMenu.takeScreenshot"

    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        app?.terminate()
    }

    @MainActor
    func launchIntoOverlay() -> XCUIElement {
        app = XCUIApplication()
        app.launchArguments = Self.LAUNCH_ARGUMENTS
        app.launch()
        return waitForOverlay()
    }

    @MainActor
    func waitForOverlay() -> XCUIElement {
        let overlay = app.groups[Self.OVERLAY_ID].firstMatch
        XCTAssertTrue(overlay.waitForExistence(timeout: Self.TIMEOUT), "overlay did not appear")
        return overlay
    }

    /// Drags on the overlay between two normalized points.
    @MainActor
    func drag(_ overlay: XCUIElement, from start: CGVector, to end: CGVector) {
        let from = overlay.coordinate(withNormalizedOffset: start)
        let to = overlay.coordinate(withNormalizedOffset: end)
        from.press(forDuration: Self.DRAG_PRESS, thenDragTo: to)
    }

    /// Drags a selection and waits until the size badge shows it.
    @MainActor
    func selectArea(_ overlay: XCUIElement) {
        drag(overlay, from: CGVector(dx: 0.3, dy: 0.3), to: CGVector(dx: 0.6, dy: 0.6))
        let badge = NSPredicate(format: "value MATCHES %@", Self.BADGE_PATTERN)
        let shown = XCTWaiter().wait(
            for: [XCTNSPredicateExpectation(predicate: badge, object: overlay)], timeout: Self.SHORT_TIMEOUT)
        XCTAssertEqual(shown, .completed, "no selection after the drag; badge: \(overlay.value as? String ?? "")")
    }

    /// The selection's screen frame, from the overlay's `overlay.selection` accessibility child.
    @MainActor
    func selectionFrame() -> CGRect {
        let selection = app.descendants(matching: .any)[Self.SELECTION_ID].firstMatch
        XCTAssertTrue(selection.waitForExistence(timeout: Self.SHORT_TIMEOUT), "no selection element")
        return selection.frame
    }

    @MainActor
    func button(_ identifier: String) -> XCUIElement {
        app.buttons[identifier].firstMatch
    }

    @MainActor
    func waitForDisappearance(_ element: XCUIElement, timeout: TimeInterval = SHORT_TIMEOUT) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    /// Waits until `condition` holds; false on timeout.
    @MainActor
    func waitUntil(timeout: TimeInterval = SHORT_TIMEOUT, _ condition: @escaping () -> Bool) -> Bool {
        let predicate = NSPredicate { _, _ in MainActor.assumeIsolated { condition() } }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// True when no save, print or share window appears within `NEGATIVE_WAIT`. The overlay panels
    /// are AX dialogs themselves, so dialogs hosting an overlay do not count.
    @MainActor
    func noModalAppears() -> Bool {
        let overlayPanels = app.dialogs.containing(.group, identifier: Self.OVERLAY_ID)
        return !waitUntil(timeout: Self.NEGATIVE_WAIT) {
            self.app.dialogs.count - overlayPanels.count + self.app.sheets.count > 0
        }
    }

    /// Copies the selection with Cmd+C (which closes the overlay) and returns the copied pixels.
    @MainActor
    func copySelectionPixels(_ overlay: XCUIElement) -> Data? {
        let changeCount = NSPasteboard.general.changeCount
        overlay.typeKey("c", modifierFlags: .command)
        XCTAssertTrue(waitForDisappearance(overlay, timeout: Self.TIMEOUT), "Cmd+C did not close the overlay")
        XCTAssertTrue(waitUntil(timeout: Self.TIMEOUT) { NSPasteboard.general.changeCount > changeCount })
        return NSPasteboard.general.data(forType: .png).flatMap(Self.pixels)
    }

    /// Starts another capture from the status menu.
    @MainActor
    func recapture() -> XCUIElement {
        let statusItem = app.statusItems.firstMatch
        XCTAssertTrue(statusItem.waitForExistence(timeout: Self.TIMEOUT), "status item not found")
        statusItem.click()
        let item = app.menuItems[Self.STATUS_MENU_CAPTURE_ID]
        XCTAssertTrue(item.waitForExistence(timeout: Self.TIMEOUT), "capture menu item not found")
        item.click()
        return waitForOverlay()
    }

    /// Decoded RGBA bytes, so encoder metadata cannot make equal images differ.
    private static func pixels(_ png: Data) -> Data? {
        guard let image = NSBitmapImageRep(data: png)?.cgImage,
              let data = image.dataProvider?.data else { return nil }
        return data as Data
    }
}
