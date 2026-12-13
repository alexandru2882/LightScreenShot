import AppKit
import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// Optional Share: temp file in the preferred format + system picker (plan §4.9.8, G15, I7, D8).
@Suite("ShareExporter")
struct ShareExporterTests {
    private static let ANCHOR = CGRect(x: 300, y: 200, width: 30, height: 29)

    @Test func writesTempFileAndHidesWhenDisabled() async throws {
        let enabled = try ExportHarness()
        enabled.preferences.showShareButton = true
        #expect(ShareExporter.isEnabled(enabled.preferences))

        let outcome = try await enabled.service().perform(.share(anchor: Self.ANCHOR), request: ExportFixture.request())

        #expect(outcome == .completed)
        let shared = try #require(enabled.sharePicker.shared.first)
        #expect(shared.anchor == Self.ANCHOR)
        #expect(shared.url.lastPathComponent == ExportFixture.defaultName(.png))
        let folder = shared.url.deletingLastPathComponent().standardizedFileURL
        #expect(folder == enabled.shareDirectory.standardizedFileURL)
        let image = try ExportFixture.decode(try Data(contentsOf: shared.url))
        #expect(ExportFixture.size(of: image) == ExportFixture.EXPECTED_NATIVE_SIZE)

        let disabled = try ExportHarness()
        #expect(!ShareExporter.isEnabled(disabled.preferences))
        let hidden = try await disabled.service().perform(.share(anchor: Self.ANCHOR), request: ExportFixture.request())
        #expect(hidden == .cancelled)
        #expect(disabled.sharePicker.shared.isEmpty)
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: disabled.shareDirectory.path)
        #expect(leftovers.isEmpty)
    }

    @Test func sharesInThePreferredFormat() async throws {
        let harness = try ExportHarness()
        harness.preferences.showShareButton = true
        harness.preferences.imageFormat = .jpeg

        _ = try await harness.service().perform(.share(anchor: Self.ANCHOR), request: ExportFixture.request())

        let url = try #require(harness.sharePicker.shared.first?.url)
        #expect(url.pathExtension == "jpg")
        #expect(ExportFixture.typeIdentifier(of: try Data(contentsOf: url)) == "public.jpeg")
    }

    @Test func dismissedPickerIsNotAnError() async throws {
        let harness = try ExportHarness()
        harness.preferences.showShareButton = true
        harness.sharePicker.choosesService = false

        let outcome = try await harness.service().perform(.share(anchor: Self.ANCHOR), request: ExportFixture.request())

        #expect(outcome == .cancelled)
    }

    @Test func unwritableDirectoryThrowsWriteFailed() async throws {
        let harness = try ExportHarness()
        let missing = harness.shareDirectory.appendingPathComponent("missing", isDirectory: true)
        let exporter = ShareExporter(picker: harness.sharePicker, naming: ExportFixture.naming, directory: missing)
        let rendered = try await ExportRenderer.render(try ExportFixture.request())

        do {
            _ = try await exporter.share(rendered, format: .png, anchor: Self.ANCHOR)
            Issue.record("expected a write failure")
        } catch {
            #expect(error.caseName == "writeFailed")
        }
        #expect(harness.sharePicker.shared.isEmpty)
    }

    @Test func anchorPanelSitsAtTheBottomCentreOfTheButton() {
        let frame = ShareAnchorPanel.frame(for: Self.ANCHOR)

        #expect(frame.origin == CGPoint(x: Self.ANCHOR.midX, y: Self.ANCHOR.minY))
        #expect(frame.size == ShareAnchorPanel.SIZE)
    }

    @Test func anchorPanelIsAnInvisibleFloatingPanel() {
        let panel = ShareAnchorPanel(anchor: Self.ANCHOR)

        #expect(panel.frame == ShareAnchorPanel.frame(for: Self.ANCHOR))
        #expect(panel.level == .floating)
        #expect(!panel.isOpaque)
        #expect(panel.backgroundColor == .clear)
        #expect(!panel.hasShadow)
        #expect(!panel.isReleasedWhenClosed)
        #expect(panel.contentView === panel.anchorView)
    }

    @Test func pickerCallbackWithoutAPendingShareIsIgnored() {
        let picker = SystemSharePicker()

        picker.sharingServicePicker(NSSharingServicePicker(items: []), didChoose: nil)
    }
}
