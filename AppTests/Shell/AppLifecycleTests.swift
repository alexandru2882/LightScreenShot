import AppKit
import Testing
@testable import ScreenshotApp

/// Reopen and Quit (report §2.2, A6, A7).
@Suite("App lifecycle")
@MainActor
struct AppLifecycleTests {
    @Test func reopenTriggersCaptureRequest() {
        let fakes = SeamFakes()
        let delegate = AppDelegate(environment: fakes.environment())
        let handled = delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: false)
        #expect(fakes.capture.requests == [.reopen])
        #expect(handled == false)
    }

    @Test func quitRemovesStatusItemAndTerminates() throws {
        let terminator = RecordingTerminator()
        let controller = StatusItemController(
            capture: RecordingCaptureRequester(), hotkey: FakeShortcutEditor(), windows: RecordingWindowPresenter(),
            permission: FakePermissionChecker(isGranted: true), terminator: terminator,
            deferrer: ManualDeferrer(), statusBar: NSStatusBar())
        controller.install()
        let quit = try #require(controller.menu?.item(withIdentifier: StatusMenuBuilder.ID.quit))

        controller.performAction(for: quit)

        #expect(controller.statusButton == nil)
        #expect(controller.menu == nil)
        #expect(terminator.terminateCount == 1)
    }

    @Test func uninstallIsIdempotent() {
        let controller = StatusItemController(
            capture: RecordingCaptureRequester(), hotkey: FakeShortcutEditor(), windows: RecordingWindowPresenter(),
            permission: FakePermissionChecker(isGranted: true), terminator: RecordingTerminator(),
            deferrer: ManualDeferrer(), statusBar: NSStatusBar())
        controller.install()
        controller.uninstall()
        controller.uninstall()
        #expect(controller.statusButton == nil)
    }
}
