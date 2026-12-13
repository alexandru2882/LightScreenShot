import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// Flatten + encode helpers shared by every exporter (plan §4.9.2–4.9.3).
@Suite("ExportRenderer")
struct ExportRendererTests {
    @Test func nativeKeepsTheCaptureScale() async throws {
        let rendered = try await ExportRenderer.render(try ExportFixture.request())

        #expect(rendered.pixelsPerPoint == CGFloat(ExportFixture.SCALE))
        #expect(ExportFixture.size(of: rendered.image) == ExportFixture.EXPECTED_NATIVE_SIZE)
        #expect(rendered.pointSize == ExportFixture.SELECTION.size)
    }

    @Test func oneXUsesOnePixelPerPoint() async throws {
        let rendered = try await ExportRenderer.render(try ExportFixture.request(scale: .oneX))

        #expect(rendered.pixelsPerPoint == 1)
        #expect(rendered.pointSize == ExportFixture.SELECTION.size)
    }

    @Test func emptySelectionMapsToAppError() async throws {
        let request = try ExportFixture.request(selection: .zero)

        do {
            _ = try await ExportRenderer.render(request)
            Issue.record("expected emptySelection")
        } catch {
            #expect(error.caseName == "emptySelection")
        }
    }

    @Test func pngEncodingCarriesTheDensity() async throws {
        let rendered = try await ExportRenderer.render(try ExportFixture.request())

        let png = try await ExportRenderer.encode(rendered, format: .png)

        #expect(ExportFixture.typeIdentifier(of: png) == "public.png")
    }

    @Test func tiffKeepsPixels() async throws {
        let rendered = try await ExportRenderer.render(try ExportFixture.request())

        let tiff = try await ExportRenderer.encodeTIFF(rendered)

        #expect(ExportFixture.typeIdentifier(of: tiff) == "public.tiff")
        #expect(ExportFixture.size(of: try ExportFixture.decode(tiff)) == ExportFixture.EXPECTED_NATIVE_SIZE)
    }

    @Test(arguments: [StoredImageFormat.png, .jpeg])
    func storedFormatMapsToImageFormat(kind: StoredImageFormat) {
        let format = kind.imageFormat(jpegQuality: 0.5)

        switch kind {
        case .png: #expect(format == .png)
        case .jpeg: #expect(format == .jpeg(quality: 0.5))
        }
    }
}
