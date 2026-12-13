import AppKit
import Core
import Testing
@testable import ScreenshotApp

@Suite("ColorPanelBridge", .serialized)
struct ColorPanelTests {
    @Test func levelAboveOverlayAndRestored() {
        let panel = NSColorPanel.shared
        let originalLevel = panel.level
        let originalHides = panel.hidesOnDeactivate
        let bridge = ColorPanelBridge(panel: panel)

        bridge.show(color: .defaultRed) { _ in }
        #expect(panel.level.rawValue > NSWindow.Level.screenSaver.rawValue)
        #expect(panel.mode == .crayon)
        #expect(bridge.isVisible)

        bridge.close()
        #expect(panel.level == originalLevel)
        #expect(panel.hidesOnDeactivate == originalHides)
        #expect(!panel.isVisible)
    }

    @Test func colorChangesAreReportedAsSRGB() {
        let panel = NSColorPanel.shared
        let bridge = ColorPanelBridge(panel: panel)
        var reported: [RGBAColor] = []
        bridge.show(color: .defaultRed) { reported.append($0) }

        panel.color = NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
        bridge.colorChanged(panel)
        bridge.close()

        #expect(reported.last == RGBAColor(red: 0, green: 0, blue: 1, alpha: 1))
    }

    @Test func closeWithoutShowLeavesPanelUntouched() {
        let panel = NSColorPanel.shared
        let level = panel.level
        ColorPanelBridge(panel: panel).close()
        #expect(panel.level == level)
    }

    @Test func rgbaRoundTripsThroughNSColor() {
        let color = RGBAColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 0.8)
        let back = RGBAColor(NSColor(color))
        #expect(abs((back?.red ?? 0) - 0.2) < 0.001)
        #expect(abs((back?.alpha ?? 0) - 0.8) < 0.001)
    }

    @Test func overlayColorButtonOpensBridgeAndSessionEndClosesIt() async throws {
        let bridge = ColorPanelBridge(panel: NSColorPanel.shared)
        let cursor = RecordingCursorSystem()
        let harness = CoordinatorHarness(screens: TestDisplays.offscreenBoth, realOverlayCursor: cursor)
        harness.spy.colorPanel = bridge
        #expect(await harness.startEditing())
        let id = TestDisplays.offscreenPrimary.displayID
        harness.coordinator.send(.activateDisplay(id))
        harness.coordinator.send(.command(.toggleFullscreen))
        let controller = try #require(harness.lastController)

        controller.toolbars.tools.colorButton.performClick(nil)
        #expect(bridge.isVisible)
        harness.coordinator.cancel()

        #expect(!bridge.isVisible)
    }
}
