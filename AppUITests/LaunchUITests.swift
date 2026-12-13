import XCTest

/// Placeholder UI test: the app launches with the fake capture hooks (plan §6.3).
/// Overlay flows are added by the Capture + Overlay module.
final class LaunchUITests: XCTestCase {
    private static let LAUNCH_TIMEOUT: TimeInterval = 10

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAppLaunchesAsAccessoryWithTestHooks() {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestFakeCapture", "-UITestPermission", "granted", "-UITestResetDefaults", "-UITestStubLoginItem"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.LAUNCH_TIMEOUT)
            || app.wait(for: .runningBackground, timeout: Self.LAUNCH_TIMEOUT))
        app.terminate()
    }
}
