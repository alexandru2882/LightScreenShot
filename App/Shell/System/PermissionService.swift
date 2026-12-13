import CoreGraphics
import Core

/// Screen Recording permission through TCC (plan §3.10, M8).
/// `isGranted` never prompts; `request()` shows the system prompt at most once per app identity.
nonisolated struct PermissionService: ScreenPermissionChecking {
    var isGranted: Bool { CGPreflightScreenCaptureAccess() }

    func request() {
        _ = CGRequestScreenCaptureAccess()
    }
}
