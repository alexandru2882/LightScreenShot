import AppKit
import Core
import Testing
@testable import ScreenshotApp

/// Hotkey-to-overlay latency with the fake provider and real panels (plan §4.2, M1 acceptance).
@Suite("Capture latency", .serialized)
struct CaptureLatencyTests {
    private static let RUNS = 10
    private static let BUDGET = Duration.milliseconds(200)

    @Test func hotkeyToOverlayUnder200ms() async throws {
        var samples: [Duration] = []
        for _ in 0..<Self.RUNS {
            let harness = CoordinatorHarness.withRealOverlays()
            let clock = ContinuousClock()
            let start = clock.now
            harness.coordinator.requestCapture(from: .hotkey)
            #expect(await waitUntil(timeout: .seconds(2)) { harness.lastController?.panels.isEmpty == false })
            samples.append(clock.now - start)
            harness.coordinator.cancel()
        }
        let median = samples.sorted()[Self.RUNS / 2]
        #expect(median < Self.BUDGET, "median \(median)")
    }
}
