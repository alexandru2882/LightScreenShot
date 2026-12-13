import CoreGraphics

/// The facts about an on-screen window that capture exclusion needs (plan §4.2 step 2, E2).
///
/// The App maps each `SCWindow` to one of these (`windowID`, `owningApplication?.bundleIdentifier`,
/// `windowLayer`) and maps the result back to `SCWindow`s by `windowID`, so Core stays free of
/// ScreenCaptureKit.
public struct WindowCandidate: Sendable, Equatable {
    public let windowID: CGWindowID
    /// Bundle identifier of the owning app; `nil` when ScreenCaptureKit reports no owner.
    public let owningBundleID: String?
    /// Window layer (window level) as reported by ScreenCaptureKit.
    public let windowLayer: Int

    public init(windowID: CGWindowID, owningBundleID: String?, windowLayer: Int) {
        self.windowID = windowID
        self.owningBundleID = owningBundleID
        self.windowLayer = windowLayer
    }
}

/// Chooses which of the app's own windows are left out of the capture (report §7).
public enum CaptureExclusion {
    /// Returns, in input order, the windows owned by `bundleID` whose layer is not `statusItemLayer`.
    ///
    /// Own windows (Preferences, About, onboarding) are excluded; the own status-item window is kept so
    /// the captured menu bar looks as in the original.
    /// - Parameters:
    ///   - windows: every on-screen window.
    ///   - bundleID: this app's bundle identifier. An empty identifier excludes nothing.
    ///   - statusItemLayer: the status-bar window layer. The App supplies
    ///     `Int(CGWindowLevelForKey(.statusWindow))`, which is 25 on current macOS.
    public static func windowsToExclude(
        _ windows: [WindowCandidate],
        bundleID: String,
        statusItemLayer: Int
    ) -> [WindowCandidate] {
        guard !bundleID.isEmpty else { return [] }
        return windows.filter { $0.owningBundleID == bundleID && $0.windowLayer != statusItemLayer }
    }
}
