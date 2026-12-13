import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// Save through a fake panel into a temporary folder (plan §4.9.6, §5 M5, I3, I4).
@Suite("FileExportIntegration")
struct FileExportIntegrationTests {
    @Test func writesDecodableFileToTempDir() async throws {
        let harness = try ExportHarness()
        let url = try ExportFixture.makeTemporaryDirectory().appendingPathComponent(ExportFixture.defaultName(.png))
        harness.savePanel.destination = SaveDestination(url: url, kind: .png)

        let outcome = try await harness.service().perform(.save, request: ExportFixture.request())

        #expect(outcome == .completed)
        let data = try Data(contentsOf: url)
        #expect(ExportFixture.typeIdentifier(of: data) == "public.png")
        let image = try ExportFixture.decode(data)
        #expect(ExportFixture.size(of: image) == ExportFixture.EXPECTED_NATIVE_SIZE)
        let marker = try ExportFixture.pixel(
            of: image, x: ExportFixture.MARKER_IN_CROP.x, y: ExportFixture.MARKER_IN_CROP.y)
        let background = try ExportFixture.pixel(
            of: image, x: ExportFixture.BACKGROUND_IN_CROP.x, y: ExportFixture.BACKGROUND_IN_CROP.y)
        #expect(marker == .marker)
        #expect(background == .background)
    }

    @Test func panelGetsTheDefaultNameAndPreferredFormat() async throws {
        let harness = try ExportHarness()
        harness.preferences.imageFormat = .jpeg

        _ = try await harness.service().perform(.save, request: ExportFixture.request())

        let request = try #require(harness.savePanel.requests.first)
        #expect(request.name == ExportFixture.defaultName(.defaultJPEG))
        #expect(request.name.hasPrefix(FileNamer.PREFIX))
        #expect(request.name.hasSuffix(".jpg"))
        #expect(request.kind == .jpeg)
    }

    @Test func encodesInTheFormatChosenInThePanel() async throws {
        let harness = try ExportHarness()
        let url = try ExportFixture.makeTemporaryDirectory().appendingPathComponent("shot.jpg")
        harness.savePanel.destination = SaveDestination(url: url, kind: .jpeg)

        _ = try await harness.service().perform(.save, request: ExportFixture.request())

        let data = try Data(contentsOf: url)
        #expect(ExportFixture.typeIdentifier(of: data) == "public.jpeg")
        let image = try ExportFixture.decode(data)
        let marker = try ExportFixture.pixel(
            of: image, x: ExportFixture.MARKER_IN_CROP.x, y: ExportFixture.MARKER_IN_CROP.y)
        #expect(marker.isClose(to: .marker, tolerance: ExportFixture.JPEG_TOLERANCE))
    }

    @Test func saveAt1xWritesPointSize() async throws {
        let harness = try ExportHarness()
        let url = try ExportFixture.makeTemporaryDirectory().appendingPathComponent("shot.png")
        harness.savePanel.destination = SaveDestination(url: url, kind: .png)

        _ = try await harness.service().perform(.save, request: ExportFixture.request(scale: .oneX))

        let image = try ExportFixture.decode(try Data(contentsOf: url))
        #expect(ExportFixture.size(of: image) == ExportFixture.EXPECTED_ONE_X_SIZE)
    }

    @Test func cancelledPanelIsNotAnError() async throws {
        let harness = try ExportHarness()
        harness.savePanel.destination = nil

        let outcome = try await harness.service().perform(.save, request: ExportFixture.request())

        #expect(outcome == .cancelled)
    }

    @Test func overwritesAnExistingFile() async throws {
        let harness = try ExportHarness()
        let url = try ExportFixture.makeTemporaryDirectory().appendingPathComponent("shot.png")
        try Data("old".utf8).write(to: url)
        harness.savePanel.destination = SaveDestination(url: url, kind: .png)

        _ = try await harness.service().perform(.save, request: ExportFixture.request())

        #expect(ExportFixture.typeIdentifier(of: try Data(contentsOf: url)) == "public.png")
    }

    /// The exporter throws `.writeFailed` with the file name for the alert; the coordinator presents
    /// it. The service keeps no session state, so the next export works ("back to idle").
    @Test func writeFailureShowsAlertAndReturnsToIdle() async throws {
        let harness = try ExportHarness()
        let alerts = RecordingAlertPresenter()
        let folder = try ExportFixture.makeTemporaryDirectory()
        let badURL = folder.appendingPathComponent("missing", isDirectory: true).appendingPathComponent("shot.png")
        harness.savePanel.destination = SaveDestination(url: badURL, kind: .png)
        let service = harness.service()
        let request = try ExportFixture.request()

        do {
            _ = try await service.perform(.save, request: request)
            Issue.record("expected a write failure")
        } catch {
            if case .writeFailed(let url, _) = error {
                #expect(url == badURL)
            } else {
                Issue.record("wrong error \(error.caseName)")
            }
            #expect(error.alertDetail?.contains("shot.png") == true)
            alerts.present(error)
        }
        #expect(alerts.presented == ["writeFailed"])

        let goodURL = folder.appendingPathComponent("shot.png")
        harness.savePanel.destination = SaveDestination(url: goodURL, kind: .png)
        let outcome = try await service.perform(.save, request: ExportFixture.request())
        #expect(outcome == .completed)
        #expect(FileManager.default.fileExists(atPath: goodURL.path))
    }

    @Test func emptySelectionThrowsBeforeThePanelOpens() async throws {
        let harness = try ExportHarness()
        let offScreen = CGRect(x: 500, y: 500, width: 10, height: 10)

        await #expect(throws: AppError.self) {
            try await harness.service().perform(.save, request: ExportFixture.request(selection: offScreen))
        }
        #expect(harness.savePanel.requests.isEmpty)
    }
}
