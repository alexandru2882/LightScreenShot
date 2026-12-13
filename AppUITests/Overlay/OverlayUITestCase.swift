import XCTest

/// Launches the app with the fake capture and an immediate capture (plan §6.3) and finds the overlay.
/// Needs `AppEnvironment.live` to wire `CaptureCoordinator.live(options:...)` into the capture slot.
class OverlayUITestCase: XCTestCase {
    static let TIMEOUT: TimeInterval = 10
    static let SHORT_TIMEOUT: TimeInterval = 2
    static let LAUNCH_ARGUMENTS = [
        "-UITestFakeCapture", "-UITestPermission", "granted", "-UITestResetDefaults", "-UITestStartCapture",
    ]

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
        let overlay = app.groups["overlay"].firstMatch
        XCTAssertTrue(overlay.waitForExistence(timeout: Self.TIMEOUT), "overlay did not appear")
        return overlay
    }

    /// Drags on the overlay between two normalized points.
    @MainActor
    func drag(_ overlay: XCUIElement, from start: CGVector, to end: CGVector) {
        let from = overlay.coordinate(withNormalizedOffset: start)
        let to = overlay.coordinate(withNormalizedOffset: end)
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    @MainActor
    func selectArea(_ overlay: XCUIElement) {
        drag(overlay, from: CGVector(dx: 0.3, dy: 0.3), to: CGVector(dx: 0.6, dy: 0.6))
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
}
