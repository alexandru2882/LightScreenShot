import Foundation

// Seams to the outside world (plan §6.2). Real adapters live in the App target; tests use fakes.

/// Screen Recording permission (TCC), e.g. `CGPreflightScreenCaptureAccess` /
/// `CGRequestScreenCaptureAccess` (plan §3.10, M8).
public protocol ScreenPermissionChecking: Sendable {
    /// Whether the process currently has Screen Recording access.
    var isGranted: Bool { get }
    /// Asks the system for access (shows the system prompt at most once).
    func request()
}

/// Launch-at-login registration state, mirroring `SMAppService.Status` (plan §4.1).
public enum LaunchAtLoginStatus: CaseIterable, Sendable {
    case enabled, notRegistered, requiresApproval, notFound
}

/// Launch at login via `SMAppService.mainApp`; status is read live, never stored (plan §3.9, M7).
public protocol LaunchAtLoginControlling: Sendable {
    var status: LaunchAtLoginStatus { get }
    /// Registers (`true`) or unregisters (`false`) the login item.
    func setEnabled(_ enabled: Bool) throws
}

/// Writes a flattened image to the general pasteboard as PNG plus TIFF (plan §4.9.5).
@MainActor
public protocol PasteboardWriting {
    func write(png: Data, tiff: Data) throws
}

/// "Quit & Reopen" after a permission grant (plan §3.10): opens a new instance of the app,
/// then terminates this one. Throws when the new instance could not be opened.
@MainActor
public protocol Relaunching {
    func relaunch() async throws
}

/// Source of the current time, injected for deterministic file names (plan §4.9.6).
/// Shadows the standard library's `Clock` inside Core; qualify as `Swift.Clock` if needed.
public protocol Clock: Sendable {
    var now: Date { get }
}

/// The real clock.
public struct SystemClock: Clock {
    public init() {}

    public var now: Date { Date() }
}
