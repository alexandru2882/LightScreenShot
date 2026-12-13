import AppKit
import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// Copy on a private named pasteboard (plan §4.9.5, §5 M5, I2).
@Suite("PasteboardIntegration")
struct PasteboardIntegrationTests {
    private let pasteboard = NSPasteboard(name: NSPasteboard.Name("ExportTests.\(UUID().uuidString)"))

    @Test func writesPNGAndTIFF() async throws {
        let harness = try ExportHarness()
        defer { pasteboard.releaseGlobally() }
        let writer = SystemPasteboardWriter(pasteboard: pasteboard)

        let outcome = try await harness.service(pasteboard: writer).perform(.copy, request: ExportFixture.request())

        #expect(outcome == .completed)
        #expect(pasteboard.pasteboardItems?.count == 1)
        let png = try #require(pasteboard.data(forType: .png))
        let tiff = try #require(pasteboard.data(forType: .tiff))
        #expect(ExportFixture.typeIdentifier(of: png) == "public.png")
        #expect(ExportFixture.typeIdentifier(of: tiff) == "public.tiff")
        for data in [png, tiff] {
            let image = try ExportFixture.decode(data)
            #expect(ExportFixture.size(of: image) == ExportFixture.EXPECTED_NATIVE_SIZE)
            let marker = try ExportFixture.pixel(
                of: image, x: ExportFixture.MARKER_IN_CROP.x, y: ExportFixture.MARKER_IN_CROP.y)
            #expect(marker == .marker)
        }
    }

    @Test func replacesPreviousContents() async throws {
        let harness = try ExportHarness()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("old", forType: .string)

        _ = try await harness.service(pasteboard: SystemPasteboardWriter(pasteboard: pasteboard))
            .perform(.copy, request: ExportFixture.request())

        #expect(pasteboard.string(forType: .string) == nil)
        #expect(pasteboard.data(forType: .png) != nil)
    }

    @Test func copyIgnoresTheFormatPreference() async throws {
        let harness = try ExportHarness()
        harness.preferences.imageFormat = .jpeg

        _ = try await harness.service().perform(.copy, request: ExportFixture.request())

        let write = try #require(harness.pasteboard.writes.first)
        #expect(ExportFixture.typeIdentifier(of: write.png) == "public.png")
        #expect(ExportFixture.typeIdentifier(of: write.tiff) == "public.tiff")
    }

    @Test func copyHonoursSaveAt1x() async throws {
        let harness = try ExportHarness()

        _ = try await harness.service().perform(.copy, request: ExportFixture.request(scale: .oneX))

        let write = try #require(harness.pasteboard.writes.first)
        let image = try ExportFixture.decode(write.png)
        #expect(ExportFixture.size(of: image) == ExportFixture.EXPECTED_ONE_X_SIZE)
    }

    @Test func pasteboardFailureThrowsAnAppError() async throws {
        let harness = try ExportHarness()
        harness.pasteboard.error = PasteboardWriteError.rejected

        await #expect(throws: AppError.self) {
            try await harness.service().perform(.copy, request: ExportFixture.request())
        }
    }
}
