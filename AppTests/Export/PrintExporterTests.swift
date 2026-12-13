import AppKit
import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// Print setup: copy of the shared print info, fit and centred, print panel (plan §4.9.7, I5).
@Suite("PrintExporter")
struct PrintExporterTests {
    @Test func printInfoFitsAndCenters() {
        let base = NSPrintInfo()
        base.horizontalPagination = .clip
        base.verticalPagination = .automatic
        base.isHorizontallyCentered = false
        base.isVerticallyCentered = false

        let info = PrintExporter.makePrintInfo(from: base)

        #expect(info.horizontalPagination == .fit)
        #expect(info.verticalPagination == .fit)
        #expect(info.isHorizontallyCentered)
        #expect(info.isVerticallyCentered)
        #expect(info !== base)
        #expect(base.horizontalPagination == .clip)
    }

    @Test func printsTheImageAtPointSizeWithThePrintPanel() async throws {
        let harness = try ExportHarness()

        let outcome = try await harness.service().perform(.print, request: ExportFixture.request())

        #expect(outcome == .completed)
        let operation = try #require(harness.printRunner.operations.first)
        #expect(operation.showsPrintPanel)
        #expect(operation.printInfo.horizontalPagination == .fit)
        #expect(operation.printInfo.isHorizontallyCentered)
        let view = try #require(operation.view as? NSImageView)
        let pointSize = ExportFixture.SELECTION.size
        #expect(view.frame.size == pointSize)
        #expect(view.image?.size == pointSize)
    }

    @Test func cancelledPrintPanelIsNotAnError() async throws {
        let harness = try ExportHarness()
        harness.printRunner.confirms = false

        let outcome = try await harness.service().perform(.print, request: ExportFixture.request())

        #expect(outcome == .cancelled)
    }

    @Test func saveAt1xPrintsAtTheSamePointSize() async throws {
        let harness = try ExportHarness()

        _ = try await harness.service().perform(.print, request: ExportFixture.request(scale: .oneX))

        let view = try #require(harness.printRunner.operations.first?.view as? NSImageView)
        #expect(view.frame.size == ExportFixture.SELECTION.size)
    }
}
