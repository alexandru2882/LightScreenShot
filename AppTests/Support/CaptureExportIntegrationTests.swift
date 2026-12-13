import AppKit
import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// End-to-end glue between the Capture and Export modules: a real `CaptureCoordinator` (fake
/// capture provider, fake overlay) driving a real `ExportService` (private pasteboard, fake panels).
@Suite("Capture to export integration")
struct CaptureExportIntegrationTests {
    private static let SCREEN = ScreenDescriptor(displayID: 1, frame: CGRect(x: 0, y: 0, width: 400, height: 300))
    private static let SELECTION_START = CGPoint(x: 10, y: 20)
    private static let SELECTION_END = CGPoint(x: 110, y: 70)
    private static let NATIVE_SIZE = CGSize(width: 200, height: 100)
    private static let ONE_X_SIZE = CGSize(width: 100, height: 50)

    /// A coordinator and an exporter that share one preferences store, like `AppEnvironment.live`.
    @MainActor
    private final class Fixture {
        let export: ExportHarness
        let seams = SeamFakes()
        let spy = SessionSpy()
        let coordinator: CaptureCoordinator

        init(pasteboard: (any PasteboardWriting)? = nil) throws {
            export = try ExportHarness()
            let spy = spy
            let environment = CaptureCoordinator.Environment(
                screens: FakeScreenListing([CaptureExportIntegrationTests.SCREEN]),
                makeOverlay: { spy.makeOverlay() },
                activation: RecordingActivation(),
                notificationCenter: NotificationCenter(),
                timeout: CaptureCoordinator.Environment.DEFAULT_TIMEOUT,
                beep: {})
            coordinator = CaptureCoordinator(
                provider: FakeCaptureProvider(),
                permission: StubPermissionChecker(isGranted: true),
                windows: seams.windows,
                alerts: seams.alerts,
                exporter: export.service(pasteboard: pasteboard),
                preferences: export.preferences,
                environment: environment)
        }

        /// Starts a capture, drags the selection and sends `action`, then waits for idle.
        func selectAndSend(_ action: EditorAction) async throws -> FakeOverlayPresenter {
            coordinator.requestCapture(from: .hotkey)
            #expect(await waitUntil { self.coordinator.phase == .editing })
            let overlay = try #require(spy.overlays.last)
            overlay.send(.mouseDown(displayID: 1, point: CaptureExportIntegrationTests.SELECTION_START, clickCount: 1))
            overlay.send(.mouseDragged(CaptureExportIntegrationTests.SELECTION_END))
            overlay.send(.mouseUp(CaptureExportIntegrationTests.SELECTION_END))
            overlay.send(action)
            #expect(await waitUntil { self.coordinator.phase == .idle })
            return overlay
        }
    }

    private func copiedPNG(saveAt1x: Bool) async throws -> CGImage {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("IntegrationTests.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let fixture = try Fixture(pasteboard: SystemPasteboardWriter(pasteboard: pasteboard))
        fixture.export.preferences.saveAt1x = saveAt1x

        let overlay = try await fixture.selectAndSend(.command(.copy))

        #expect(overlay.closeCount == 1)
        #expect(fixture.seams.alerts.presented.isEmpty)
        let png = try #require(pasteboard.data(forType: .png))
        #expect(pasteboard.data(forType: .tiff) != nil)
        return try ExportFixture.decode(png)
    }

    @Test func copyPutsTheSelectionAtCaptureScaleOnThePasteboard() async throws {
        let image = try await copiedPNG(saveAt1x: false)
        #expect(ExportFixture.size(of: image) == Self.NATIVE_SIZE)
    }

    @Test func saveAt1xPreferenceReachesTheExporterThroughTheRequest() async throws {
        let image = try await copiedPNG(saveAt1x: true)
        #expect(ExportFixture.size(of: image) == Self.ONE_X_SIZE)
    }

    @Test func saveWritesADecodableFileToTheChosenDestination() async throws {
        let fixture = try Fixture()
        let url = fixture.export.shareDirectory.appendingPathComponent("integration.png")
        fixture.export.savePanel.destination = SaveDestination(url: url, kind: .png)

        _ = try await fixture.selectAndSend(.command(.save))

        #expect(fixture.seams.alerts.presented.isEmpty)
        let image = try ExportFixture.decode(try Data(contentsOf: url))
        #expect(ExportFixture.size(of: image) == Self.NATIVE_SIZE)
    }

    @Test func cancelledSavePanelEndsTheSessionSilently() async throws {
        let fixture = try Fixture()
        fixture.export.savePanel.destination = nil

        let overlay = try await fixture.selectAndSend(.command(.save))

        #expect(overlay.closeCount == 1)
        #expect(fixture.export.savePanel.requests.count == 1)
        #expect(fixture.seams.alerts.presented.isEmpty)
        #expect(fixture.seams.windows.shown.isEmpty)
    }

    @Test func pasteboardFailureIsPresentedAsAnAlertAfterTheOverlayCloses() async throws {
        let failing = RecordingPasteboardWriter()
        failing.error = PasteboardWriteError.rejected
        let fixture = try Fixture(pasteboard: failing)

        let overlay = try await fixture.selectAndSend(.command(.copy))

        #expect(overlay.closeCount == 1)
        #expect(fixture.seams.alerts.presented == ["encodeFailed"])
        #expect(!fixture.coordinator.isActive)
    }
}
