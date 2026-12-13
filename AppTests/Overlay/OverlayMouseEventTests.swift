import AppKit
import Core
import Testing
@testable import ScreenshotApp

/// Real `NSEvent`s through the overlay panel (window → `OverlayView` → coordinator), the path the
/// UI tests drive with synthetic drags.
@Suite("Overlay mouse events", .serialized)
struct OverlayMouseEventTests {
    private let start = CGPoint(x: 20, y: 30)
    private let end = CGPoint(x: 120, y: 90)

    private func mouseEvent(_ type: NSEvent.EventType, at point: CGPoint, in window: NSWindow, clicks: Int = 1) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1))
    }

    @Test func dragThroughThePanelCreatesASelectionAndBadge() async throws {
        let harness = CoordinatorHarness.withRealOverlays()
        #expect(await harness.startEditing())
        defer { harness.coordinator.cancel() }
        let controller = try #require(harness.lastController)
        let id = TestDisplays.offscreenPrimary.displayID
        let view = try #require(controller.view(for: id))
        let panel = try #require(view.window)

        panel.sendEvent(try mouseEvent(.leftMouseDown, at: start, in: panel))
        panel.sendEvent(try mouseEvent(.leftMouseDragged, at: CGPoint(x: 70, y: 60), in: panel))
        panel.sendEvent(try mouseEvent(.leftMouseDragged, at: end, in: panel))
        panel.sendEvent(try mouseEvent(.leftMouseUp, at: end, in: panel))

        let selection = try #require(harness.coordinator.state?.selection)
        #expect(selection.displayID == id)
        #expect(selection.selection?.rect == CGRect(x: 20, y: 30, width: 100, height: 60))
        #expect(view.badgeText == "200x120")
        #expect(view.accessibilityValue() as? String == "200x120")
    }

    @Test func doubleClickThroughThePanelSelectsTheWholeScreen() async throws {
        let harness = CoordinatorHarness.withRealOverlays()
        #expect(await harness.startEditing())
        defer { harness.coordinator.cancel() }
        let id = TestDisplays.offscreenPrimary.displayID
        let view = try #require(harness.lastController?.view(for: id))
        let panel = try #require(view.window)

        let inside = CGPoint(x: 60, y: 60)
        panel.sendEvent(try mouseEvent(.leftMouseDown, at: start, in: panel))
        panel.sendEvent(try mouseEvent(.leftMouseDragged, at: end, in: panel))
        panel.sendEvent(try mouseEvent(.leftMouseUp, at: end, in: panel))
        for clicks in 1...2 {
            panel.sendEvent(try mouseEvent(.leftMouseDown, at: inside, in: panel, clicks: clicks))
            panel.sendEvent(try mouseEvent(.leftMouseUp, at: inside, in: panel, clicks: clicks))
        }

        #expect(harness.coordinator.state?.selection?.selection?.rect == view.bounds)
    }
}
