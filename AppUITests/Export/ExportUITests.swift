import AppKit
import XCTest

/// Export flows through the overlay with the fake capture (plan §5 M5, §6.3).
///
/// They rely on the overlay exposing the accessibility identifiers in `ExportUIIdentifiers`; a
/// missing overlay or save panel fails the test. They need Accessibility / automation approval
/// and run only with `./scripts/test.sh --ui`.
final class ExportUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testCmdCCopiesAndClosesOverlay() throws {
        let flow = ExportFlow()
        defer { flow.app.terminate() }
        let changeCount = NSPasteboard.general.changeCount
        let overlay = try flow.launchAndSelect()

        overlay.typeKey("c", modifierFlags: .command)

        XCTAssertTrue(overlay.waitForNonExistence(timeout: ExportFlow.UI_TIMEOUT))
        XCTAssertGreaterThan(NSPasteboard.general.changeCount, changeCount)
        XCTAssertNotNil(NSPasteboard.general.data(forType: .png))
        XCTAssertNotNil(NSPasteboard.general.data(forType: .tiff))
    }

    @MainActor
    func testCmdSOpensSavePanelWithDefaultName() throws {
        let flow = ExportFlow()
        defer { flow.app.terminate() }
        let overlay = try flow.launchAndSelect()

        overlay.typeKey("s", modifierFlags: .command)

        let value = try flow.savePanelNameField().value as? String ?? ""
        XCTAssertTrue(value.hasPrefix(ExportFlow.DEFAULT_NAME_PREFIX), value)
        XCTAssertTrue(value.hasSuffix(".png"), value)
        XCTAssertFalse(value.contains(":"), value)
        flow.app.typeKey(.escape, modifierFlags: [])
    }

    @MainActor
    func testCloseButtonDiscards() throws {
        let flow = ExportFlow()
        defer { flow.app.terminate() }
        let changeCount = NSPasteboard.general.changeCount
        let overlay = try flow.launchAndSelect()

        flow.app.buttons[ExportUIIdentifiers.closeButton].click()

        XCTAssertTrue(overlay.waitForNonExistence(timeout: ExportFlow.UI_TIMEOUT))
        XCTAssertEqual(NSPasteboard.general.changeCount, changeCount)
        XCTAssertFalse(flow.app.dialogs.firstMatch.exists)
    }

    /// I3: the panel's own last-folder memory (also in `Tests/MANUAL_SMOKE.md`).
    @MainActor
    func testSavePanelReopensInLastFolder() throws {
        let flow = ExportFlow()
        defer { flow.app.terminate() }
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExportUITests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        try flow.saveOnce(into: folder)
        XCTAssertFalse(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)

        let overlay = try flow.recaptureAndSelect()
        overlay.typeKey("s", modifierFlags: .command)
        _ = try flow.savePanelNameField()
        let location = flow.app.dialogs.firstMatch.popUpButtons
            .matching(NSPredicate(format: "value CONTAINS %@", folder.lastPathComponent)).firstMatch
        XCTAssertTrue(location.waitForExistence(timeout: ExportFlow.UI_TIMEOUT))
        flow.app.typeKey(.escape, modifierFlags: [])
    }
}

/// Launch, select and save steps shared by the export UI tests.
@MainActor
struct ExportFlow {
    static let UI_TIMEOUT: TimeInterval = 10
    static let DEFAULT_NAME_PREFIX = "Screenshot at "
    private static let LAUNCH_ARGUMENTS = [
        "-UITestFakeCapture", "-UITestPermission", "granted", "-UITestResetDefaults", "-UITestStartCapture",
        "-UITestStubLoginItem",
    ]
    private static let BADGE_PATTERN = "^[0-9]+x[0-9]+$"
    private static let DRAG_PRESS: TimeInterval = 0.1
    private static let SELECTION_START = CGVector(dx: 0.3, dy: 0.3)
    private static let SELECTION_END = CGVector(dx: 0.6, dy: 0.6)
    private static let SAVE_PANEL_NAME_FIELD = "saveAsNameTextField"

    let app: XCUIApplication

    init() {
        app = XCUIApplication()
        app.launchArguments = Self.LAUNCH_ARGUMENTS
    }

    /// Drives an app another helper already launched.
    init(launched app: XCUIApplication) {
        self.app = app
    }

    /// Launches with `-UITestStartCapture` and drags a selection on the overlay.
    func launchAndSelect() throws -> XCUIElement {
        app.launch()
        return try selectOnOverlay()
    }

    /// Starts another capture from the status menu and drags a selection.
    func recaptureAndSelect() throws -> XCUIElement {
        app.menuBars.statusItems.firstMatch.click()
        app.menuItems[ExportUIIdentifiers.captureMenuItem].click()
        return try selectOnOverlay()
    }

    func savePanelNameField() throws -> XCUIElement {
        let dialog = app.dialogs.firstMatch
        let field = dialog.textFields[Self.SAVE_PANEL_NAME_FIELD]
        if field.waitForExistence(timeout: Self.UI_TIMEOUT) { return field }
        let anyField = dialog.textFields.firstMatch
        return try XCTUnwrap(anyField.exists ? anyField : nil, "save panel name field not found")
    }

    /// Saves once into `folder` through Go to Folder (Cmd+Shift+G).
    func saveOnce(into folder: URL) throws {
        let overlay = try launchAndSelect()
        overlay.typeKey("s", modifierFlags: .command)
        _ = try savePanelNameField()
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(folder.path + "\n")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.dialogs.firstMatch.waitForNonExistence(timeout: Self.UI_TIMEOUT))
    }

    /// Waits for the overlay, drags a selection and waits until the size badge shows it.
    func selectOnOverlay() throws -> XCUIElement {
        let overlay = app.groups[ExportUIIdentifiers.overlay].firstMatch
        let isShown = overlay.waitForExistence(timeout: Self.UI_TIMEOUT)
        let element = try XCTUnwrap(isShown ? overlay : nil, "overlay '\(ExportUIIdentifiers.overlay)' did not appear")
        let start = element.coordinate(withNormalizedOffset: Self.SELECTION_START)
        start.press(forDuration: Self.DRAG_PRESS, thenDragTo: element.coordinate(withNormalizedOffset: Self.SELECTION_END))
        let badge = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value MATCHES %@", Self.BADGE_PATTERN), object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [badge], timeout: Self.UI_TIMEOUT), .completed, "no selection after the drag")
        return element
    }
}

/// Identifiers the overlay and status menu are expected to expose (plan §4.6: every button has
/// one). Keep in sync with the Capture + Overlay and Shell modules.
enum ExportUIIdentifiers {
    // Must match OverlayView ("overlay" group), ActionToolbarView and StatusMenuBuilder.ID.
    static let overlay = "overlay"
    static let closeButton = "overlay.action.close"
    static let captureMenuItem = "statusMenu.takeScreenshot"
}
