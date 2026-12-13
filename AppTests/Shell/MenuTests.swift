import AppKit
import Testing
@testable import ScreenshotApp

/// The status item and its menu (plan §4.1, B1–B13, NR-8).
@Suite("Status menu")
@MainActor
struct MenuTests {
    private let capture = RecordingCaptureRequester()
    private let hotkey = FakeShortcutEditor()
    private let windows = RecordingWindowPresenter()
    private let permission = FakePermissionChecker(isGranted: true)
    private let terminator = RecordingTerminator()
    private let deferrer = ManualDeferrer()

    private func makeController() -> StatusItemController {
        StatusItemController(
            capture: capture, hotkey: hotkey, windows: windows, permission: permission,
            terminator: terminator, deferrer: deferrer, statusBar: NSStatusBar())
    }

    private func item(_ id: NSUserInterfaceItemIdentifier, in controller: StatusItemController) -> NSMenuItem? {
        controller.menu?.item(withIdentifier: id)
    }

    @Test func takeScreenshotItemShowsCurrentShortcut() {
        let controller = makeController()
        controller.install()
        let take = item(StatusMenuBuilder.ID.takeScreenshot, in: controller)
        #expect(take?.keyEquivalent == "9")
        #expect(take?.keyEquivalentModifierMask == [.command, .shift])

        hotkey.shortcut = MenuShortcut(keyEquivalent: "k", modifiers: [.control, .option])
        controller.refresh()
        let updated = item(StatusMenuBuilder.ID.takeScreenshot, in: controller)
        #expect(updated?.keyEquivalent == "k")
        #expect(updated?.keyEquivalentModifierMask == [.control, .option])
    }

    @Test func grantAccessItemVisibleOnlyWhenNotGranted() {
        let controller = makeController()
        controller.install()
        #expect(item(StatusMenuBuilder.ID.grantAccess, in: controller) == nil)

        permission.isGranted = false
        controller.refresh()
        #expect(item(StatusMenuBuilder.ID.grantAccess, in: controller) != nil)

        permission.isGranted = true
        controller.refresh()
        #expect(item(StatusMenuBuilder.ID.grantAccess, in: controller) == nil)
    }

    @Test func menuRebuildsWhenPermissionChangedBeforeOpening() throws {
        let controller = makeController()
        controller.install()
        permission.isGranted = false
        let menu = try #require(controller.menu)
        controller.menuNeedsUpdate(menu)
        #expect(item(StatusMenuBuilder.ID.grantAccess, in: controller) != nil)
    }

    @Test func menuHasItemsInPlanOrder() throws {
        permission.isGranted = false
        let controller = makeController()
        controller.install()
        let menu = try #require(controller.menu)
        let ids = menu.items.map { $0.isSeparatorItem ? "-" : ($0.identifier?.rawValue ?? "?") }
        #expect(ids == [
            StatusMenuBuilder.ID.takeScreenshot.rawValue, StatusMenuBuilder.ID.grantAccess.rawValue, "-",
            StatusMenuBuilder.ID.preferences.rawValue, StatusMenuBuilder.ID.about.rawValue, "-",
            StatusMenuBuilder.ID.quit.rawValue,
        ])
        #expect(menu.item(withIdentifier: StatusMenuBuilder.ID.preferences)?.keyEquivalent == ",")
        #expect(menu.item(withIdentifier: StatusMenuBuilder.ID.quit)?.keyEquivalent == "q")
    }

    @Test func takeScreenshotIsDeferredUntilTheMenuCloses() throws {
        let controller = makeController()
        controller.install()
        let take = try #require(item(StatusMenuBuilder.ID.takeScreenshot, in: controller))
        controller.performAction(for: take)
        #expect(capture.requests.isEmpty)
        #expect(deferrer.pendingCount == 1)

        deferrer.runPending()
        #expect(capture.requests == [.menu])
    }

    @Test func itemsRouteToTheirWindows() throws {
        permission.isGranted = false
        let controller = makeController()
        controller.install()
        for id in [StatusMenuBuilder.ID.grantAccess, StatusMenuBuilder.ID.preferences, StatusMenuBuilder.ID.about] {
            controller.performAction(for: try #require(item(id, in: controller)))
        }
        #expect(windows.shown == [.onboarding, .preferences, .about])
    }

    @Test func warningItemOpensPreferences() throws {
        hotkey.isRegistered = false
        let controller = makeController()
        controller.install()
        controller.performAction(for: try #require(item(StatusMenuBuilder.ID.shortcutWarning, in: controller)))
        #expect(windows.shown == [.preferences])
    }

    @Test func statusButtonUsesTemplateSymbolWithAccessibilityLabel() throws {
        let controller = makeController()
        controller.install()
        let button = try #require(controller.statusButton)
        #expect(button.image?.isTemplate == true)
        #expect(button.accessibilityLabel()?.isEmpty == false)
    }

    @Test func installTwiceKeepsOneItem() {
        let controller = makeController()
        controller.install()
        let first = controller.statusButton
        controller.install()
        #expect(controller.statusButton === first)
    }
}
