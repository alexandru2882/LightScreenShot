import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// The seam initializer used by `AppEnvironment.live` (SEAMS.md: preferences, clock, pasteboard).
@Suite("ExportService")
struct ExportServiceTests {
    @Test func productionInitializerCopiesThroughTheInjectedPasteboard() async throws {
        let harness = try ExportHarness()
        let service = ExportService(
            preferences: harness.preferences, clock: FixedClock(now: ExportFixture.FIXED_DATE),
            pasteboard: harness.pasteboard)

        let outcome = try await service.perform(.copy, request: ExportFixture.request())

        #expect(outcome == .completed)
        #expect(harness.pasteboard.writes.count == 1)
    }

    @Test func eachCallIsIndependent() async throws {
        let harness = try ExportHarness()
        let service = harness.service()
        harness.pasteboard.error = PasteboardWriteError.rejected
        await #expect(throws: AppError.self) {
            try await service.perform(.copy, request: ExportFixture.request())
        }

        harness.pasteboard.error = nil
        let outcome = try await service.perform(.copy, request: ExportFixture.request())

        #expect(outcome == .completed)
    }
}
