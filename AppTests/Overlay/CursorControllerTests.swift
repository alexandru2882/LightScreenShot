import AppKit
import Core
import Testing
@testable import ScreenshotApp

@Suite("CursorController")
struct CursorControllerTests {
    @Test func repeatedHideHidesOnceAndRestoreBalances() {
        let system = RecordingCursorSystem()
        let cursor = CursorController(system: system)

        cursor.setHidden(true)
        cursor.setHidden(true)
        #expect(system.hideCount == 1)
        cursor.setHidden(false)
        cursor.setHidden(false)

        #expect(system.balance == 0)
        #expect(!cursor.isHidden)
    }

    @Test func restoreUnhidesAndResetsTheCursor() {
        let system = RecordingCursorSystem()
        let cursor = CursorController(system: system)
        cursor.setHidden(true)

        cursor.restore()
        cursor.restore()

        #expect(system.balance == 0)
        #expect(system.resetCount == 2)
    }

    @Test func brushShowsCrosshairOtherKindsPassThrough() {
        let system = RecordingCursorSystem()
        let cursor = CursorController(system: system)

        cursor.show(.brush)
        cursor.show(.openHand)

        #expect(system.kinds == [.crosshair, .openHand])
    }

    /// Drawing hides the cursor (H12); every exit path must leave it visible (plan §3.8 invariant).
    private func drawingHarness(_ cursor: RecordingCursorSystem) async throws -> CoordinatorHarness {
        let harness = CoordinatorHarness.withRealOverlays(cursor: cursor)
        #expect(await harness.startEditing())
        let id = TestDisplays.offscreenPrimary.displayID
        harness.coordinator.send(.activateDisplay(id))
        harness.coordinator.send(.command(.toggleFullscreen))
        harness.coordinator.send(.selectTool(.pencil))
        harness.coordinator.send(.mouseDown(displayID: id, point: CGPoint(x: 20, y: 20), clickCount: 1))
        harness.coordinator.send(.mouseDragged(CGPoint(x: 40, y: 40)))
        #expect(cursor.balance == 1)
        return harness
    }

    @Test func hideUnhideBalancedOnSuccess() async throws {
        let cursor = RecordingCursorSystem()
        let harness = try await drawingHarness(cursor)

        harness.coordinator.send(.command(.copy))

        #expect(cursor.balance == 0)
        #expect(await waitUntil { harness.coordinator.phase == .idle })
    }

    @Test func hideUnhideBalancedOnCancel() async throws {
        let cursor = RecordingCursorSystem()
        let harness = try await drawingHarness(cursor)

        harness.coordinator.send(.command(.close))

        #expect(cursor.balance == 0)
        #expect(harness.coordinator.phase == .idle)
    }

    @Test func hideUnhideBalancedOnError() async throws {
        let cursor = RecordingCursorSystem()
        let harness = try await drawingHarness(cursor)
        harness.seams.exporter.result = .failure(.writeFailed(url: URL(fileURLWithPath: "/tmp/x.png"), underlying: CocoaError(.fileWriteNoPermission)))

        harness.coordinator.send(.command(.save))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(cursor.balance == 0)
        #expect(harness.seams.alerts.presented == ["writeFailed"])
    }

    @Test func hideUnhideBalancedOnScreenChange() async throws {
        let cursor = RecordingCursorSystem()
        let harness = try await drawingHarness(cursor)

        harness.notifications.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)

        #expect(cursor.balance == 0)
        #expect(harness.coordinator.phase == .idle)
    }

    @Test func mouseUpShowsTheCursorAgain() async throws {
        let cursor = RecordingCursorSystem()
        let harness = try await drawingHarness(cursor)

        harness.coordinator.send(.mouseUp(CGPoint(x: 40, y: 40)))

        #expect(cursor.balance == 0)
        harness.coordinator.cancel()
    }
}
