import Foundation

/// Test hooks from the command line (plan §6.3) and unit-test host detection.
///
/// The `-UITest…` arguments are honoured only in Debug builds (`current`); `parse` itself is
/// pure so it is tested in every configuration.
nonisolated struct LaunchOptions: Equatable, Sendable {
    enum PermissionOverride: String, Sendable {
        case granted, denied
    }

    static let FAKE_CAPTURE_ARGUMENT = "-UITestFakeCapture"
    static let PERMISSION_ARGUMENT = "-UITestPermission"
    static let RESET_DEFAULTS_ARGUMENT = "-UITestResetDefaults"
    static let START_CAPTURE_ARGUMENT = "-UITestStartCapture"
    static let STUB_LOGIN_ITEM_ARGUMENT = "-UITestStubLoginItem"
    /// Set by Xcode in a process that hosts a unit-test bundle.
    static let TEST_HOST_ENVIRONMENT_KEYS = ["XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier"]

    /// Inject `FakeCaptureProvider` instead of ScreenCaptureKit.
    let useFakeCapture: Bool
    /// Replace the real Screen Recording check with a fixed answer.
    let permissionOverride: PermissionOverride?
    /// Use a fresh, suite-named `UserDefaults`.
    let resetDefaults: Bool
    /// Start a capture right after launch.
    let startCapture: Bool
    /// Replace `SMAppService` with a login item that is never registered, so UI runs leave no
    /// login item behind (plan §6.1).
    let stubLoginItem: Bool
    /// The process only hosts unit tests: start no services (status item, hotkey, onboarding).
    let isHostedByUnitTests: Bool

    static let standard = LaunchOptions(
        useFakeCapture: false, permissionOverride: nil, resetDefaults: false, startCapture: false,
        stubLoginItem: false, isHostedByUnitTests: false)

    /// Options for this process.
    static var current: LaunchOptions {
        let info = ProcessInfo.processInfo
        #if DEBUG
        return parse(arguments: info.arguments, environment: info.environment)
        #else
        return parse(arguments: [], environment: info.environment)
        #endif
    }

    static func parse(arguments: [String], environment: [String: String]) -> LaunchOptions {
        LaunchOptions(
            useFakeCapture: arguments.contains(FAKE_CAPTURE_ARGUMENT),
            permissionOverride: value(after: PERMISSION_ARGUMENT, in: arguments).flatMap(PermissionOverride.init(rawValue:)),
            resetDefaults: arguments.contains(RESET_DEFAULTS_ARGUMENT),
            startCapture: arguments.contains(START_CAPTURE_ARGUMENT),
            stubLoginItem: arguments.contains(STUB_LOGIN_ITEM_ARGUMENT),
            isHostedByUnitTests: TEST_HOST_ENVIRONMENT_KEYS.contains { environment[$0] != nil })
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }
}
