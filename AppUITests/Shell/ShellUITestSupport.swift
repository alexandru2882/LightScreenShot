import XCTest

/// Launch and navigation helpers for the Shell UI tests. Identifiers repeat
/// `ShellAccessibilityID` and `StatusMenuBuilder.ID` in the app (UI tests cannot import it).
enum ShellUI {
    static let TIMEOUT: TimeInterval = 10

    enum ID {
        static let preferencesWindow = "shell.preferencesWindow"
        static let aboutWindow = "shell.aboutWindow"
        static let onboardingWindow = "shell.onboardingWindow"
        static let menuPreferences = "statusMenu.preferences"
        static let menuAbout = "statusMenu.about"
        static let menuTakeScreenshot = "statusMenu.takeScreenshot"
        static let imageFormat = "prefs.imageFormat"
        static let aboutVersion = "about.version"
        static let aboutLicences = "about.licences"
        static let aboutPrivacy = "about.privacy"
        static let onboardingPermissionStep = "onboarding.permissionStep"
        static let onboardingGrantAccess = "onboarding.grantAccess"
        static let onboardingLoginItemStep = "onboarding.loginItemStep"
        static let onboardingStartAtLogin = "onboarding.startAtLogin"
        static let onboardingHotkeyStep = "onboarding.hotkeyStep"
    }

    /// Fresh defaults (so onboarding shows) and fake capture, with a fixed permission answer.
    /// `-UITestStubLoginItem`: onboarding's pre-checked "Start at login" must not register the
    /// test build as a real login item when a test clicks Done.
    @MainActor
    static func launch(permission: String = "granted", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-UITestFakeCapture", "-UITestPermission", permission, "-UITestResetDefaults", "-UITestStubLoginItem",
        ] + extra
        app.launch()
        return app
    }

    /// Opens the status menu and chooses an item by identifier.
    @MainActor
    static func chooseStatusMenuItem(_ id: String, in app: XCUIApplication) throws {
        let statusItem = app.statusItems.firstMatch
        let isShown = statusItem.waitForExistence(timeout: TIMEOUT)
        try XCTUnwrap(isShown ? statusItem : nil, "status item not found").click()
        let item = app.menuItems[id]
        XCTAssertTrue(item.waitForExistence(timeout: TIMEOUT), "menu item \(id)")
        item.click()
    }

    /// A SwiftUI `Text`'s string: macOS exposes it as the value, sometimes as the label.
    @MainActor
    static func text(of element: XCUIElement) -> String {
        let value = element.value as? String ?? ""
        return value.isEmpty ? element.label : value
    }

    /// Clicks the element's centre. Element clicks inside a SwiftUI grouped `Form` fail with
    /// "Unable to find hit point for ScrollView" while the accessory app is not frontmost.
    @MainActor
    static func click(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
    }

    /// Dismisses onboarding if a fresh-defaults launch shows it.
    @MainActor
    static func dismissOnboardingIfShown(in app: XCUIApplication) {
        let onboarding = app.windows[ID.onboardingWindow]
        guard onboarding.waitForExistence(timeout: TIMEOUT / 2) else { return }
        click(onboarding.buttons["onboarding.done"])
    }
}
