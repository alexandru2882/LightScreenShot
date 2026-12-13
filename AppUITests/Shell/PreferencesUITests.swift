import XCTest

/// Preferences and About through the status menu (plan M6).
final class PreferencesUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAboutShowsVersionAndLicences() throws {
        let app = ShellUI.launch()
        defer { app.terminate() }
        ShellUI.dismissOnboardingIfShown(in: app)
        try ShellUI.chooseStatusMenuItem(ShellUI.ID.menuAbout, in: app)

        let about = app.windows[ShellUI.ID.aboutWindow]
        XCTAssertTrue(about.waitForExistence(timeout: ShellUI.TIMEOUT))
        let version = about.staticTexts[ShellUI.ID.aboutVersion]
        XCTAssertTrue(version.exists)
        XCTAssertTrue(ShellUI.text(of: version).hasPrefix("Version "), ShellUI.text(of: version))
        for fragment in ["KeyboardShortcuts", "Permission is hereby granted"] {
            let predicate = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", fragment, fragment)
            XCTAssertTrue(about.staticTexts.matching(predicate).firstMatch.exists, fragment)
        }
    }

    /// M6 `changeFormatToJPEGAffectsSavePanel`.
    @MainActor
    func testChangeFormatToJPEGAffectsSavePanel() throws {
        let app = ShellUI.launch()
        defer { app.terminate() }
        ShellUI.dismissOnboardingIfShown(in: app)
        try ShellUI.chooseStatusMenuItem(ShellUI.ID.menuPreferences, in: app)

        let prefs = app.windows[ShellUI.ID.preferencesWindow]
        XCTAssertTrue(prefs.waitForExistence(timeout: ShellUI.TIMEOUT))
        let format = prefs.popUpButtons[ShellUI.ID.imageFormat]
        XCTAssertTrue(format.waitForExistence(timeout: ShellUI.TIMEOUT))
        ShellUI.click(format)
        let jpeg = app.menuItems["JPEG"]
        XCTAssertTrue(jpeg.waitForExistence(timeout: ShellUI.TIMEOUT))
        jpeg.click()
        XCTAssertEqual(format.value as? String, "JPEG")
        prefs.typeKey("w", modifierFlags: .command)

        try ShellUI.chooseStatusMenuItem(ShellUI.ID.menuTakeScreenshot, in: app)
        // The overlay panel itself is an AX dialog, so find the save panel by its name field.
        let flow = ExportFlow(launched: app)
        let overlay = try flow.selectOnOverlay()
        overlay.typeKey("s", modifierFlags: .command)

        let name = try flow.savePanelNameField().value as? String ?? ""
        XCTAssertTrue(name.lowercased().hasSuffix(".jpg") || name.lowercased().hasSuffix(".jpeg"), name)
        app.typeKey(.escape, modifierFlags: [])
    }
}

/// NR-9: About has no links.
final class AboutUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAboutHasNoLinks() throws {
        let app = ShellUI.launch()
        defer { app.terminate() }
        ShellUI.dismissOnboardingIfShown(in: app)
        try ShellUI.chooseStatusMenuItem(ShellUI.ID.menuAbout, in: app)

        let about = app.windows[ShellUI.ID.aboutWindow]
        XCTAssertTrue(about.waitForExistence(timeout: ShellUI.TIMEOUT))
        XCTAssertEqual(about.links.count, 0)
        XCTAssertTrue(about.staticTexts[ShellUI.ID.aboutPrivacy].exists)
    }
}
