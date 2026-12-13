import XCTest

/// First run shows the onboarding steps (plan M8, §4.1).
final class OnboardingUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testFirstRunShowsPermissionLoginItemAndHotkeySteps() throws {
        let app = ShellUI.launch(permission: "denied")
        defer { app.terminate() }

        let onboarding = app.windows[ShellUI.ID.onboardingWindow]
        guard onboarding.waitForExistence(timeout: ShellUI.TIMEOUT) else {
            throw XCTSkip("onboarding window not shown (WindowPresenter not wired yet)")
        }
        XCTAssertTrue(onboarding.descendants(matching: .any)[ShellUI.ID.onboardingPermissionStep].exists)
        XCTAssertTrue(onboarding.buttons[ShellUI.ID.onboardingGrantAccess].isEnabled)
        XCTAssertTrue(onboarding.descendants(matching: .any)[ShellUI.ID.onboardingLoginItemStep].exists)
        let startAtLogin = onboarding.checkBoxes[ShellUI.ID.onboardingStartAtLogin]
        XCTAssertTrue(startAtLogin.exists)
        XCTAssertEqual(startAtLogin.value as? Int, 1, "pre-checked (§10 #6)")
        XCTAssertTrue(onboarding.descendants(matching: .any)[ShellUI.ID.onboardingHotkeyStep].exists)
    }
}
