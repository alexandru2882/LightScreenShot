#if DEBUG
import Core
import CoreGraphics

/// Capture without ScreenCaptureKit or TCC, for tests and `-UITestFakeCapture` (plan §6.3).
/// Each screen gets a `FakeCaptureImage` checkerboard at `frame × scale` pixels.
nonisolated struct FakeCaptureProvider: ScreenCaptureProviding {
    /// Scripted outcome of every `captureAll` call.
    enum Behavior: Sendable {
        case succeed
        case fail(CaptureError)
        /// Succeeds after the delay.
        case delay(Duration)
        /// Never returns on its own (until cancelled); drives the timeout path.
        case hang
    }

    static let DEFAULT_SCALE: CGFloat = 2
    /// Long enough to outlast any capture timeout.
    private static let HANG_DURATION = Duration.seconds(3600)

    let behavior: Behavior
    let scale: CGFloat

    init(behavior: Behavior = .succeed, scale: CGFloat = DEFAULT_SCALE) {
        self.behavior = behavior
        self.scale = scale
    }

    func captureAll(_ screens: [ScreenDescriptor]) async throws -> [CapturedDisplay] {
        switch behavior {
        case .succeed: break
        case .fail(let error): throw error
        case .delay(let duration): try await Task.sleep(for: duration)
        case .hang: try await Task.sleep(for: Self.HANG_DURATION)
        }
        guard !screens.isEmpty else { throw CaptureError.noDisplays }
        return try screens.map(display(for:))
    }

    private func display(for screen: ScreenDescriptor) throws -> CapturedDisplay {
        let width = Int((screen.frame.width * scale).rounded())
        let height = Int((screen.frame.height * scale).rounded())
        guard let image = FakeCaptureImage.make(width: width, height: height) else {
            throw CaptureError.captureFailed("fake image \(width)x\(height)")
        }
        return CapturedDisplay(screen: screen, image: image)
    }
}
#endif
