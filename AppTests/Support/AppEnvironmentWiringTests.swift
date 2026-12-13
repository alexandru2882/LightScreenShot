import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// `AppEnvironment.live` wires each module's real implementation into its seam and shares one
/// instance of every collaborator across modules (plan §3.4).
@Suite("AppEnvironment wiring")
struct AppEnvironmentWiringTests {
    private static let FAKE_CAPTURE_GRANTED = ["App", "-UITestFakeCapture", "-UITestPermission", "granted"]

    private func live(_ arguments: [String] = ["App"]) -> AppEnvironment {
        AppEnvironment.live(options: LaunchOptions.parse(arguments: arguments, environment: [:]))
    }

    @Test func liveUsesModuleImplementations() {
        let environment = live()
        #expect(environment.capture is CaptureCoordinator)
        #expect(environment.exporter is ExportService)
        #expect(environment.windows is WindowPresenter)
        #expect(environment.statusItem is StatusItemController)
        #expect(environment.hotkey is HotkeyController)
        #expect(environment.launchAtLogin is LaunchAtLoginService)
        #expect(environment.alerts is AlertPresenter)
    }

    /// UI tests must never register the test build as a real login item.
    @Test func stubLoginItemArgumentReplacesTheLoginItemService() {
        #expect(live(["App", "-UITestStubLoginItem"]).launchAtLogin is StubLaunchAtLogin)
    }

    @Test func withoutOverrideThePermissionCheckIsReal() {
        #expect(live().permission is PermissionService)
    }

    @Test func coordinatorSharesTheEnvironmentCollaborators() throws {
        let environment = live(["App", "-UITestResetDefaults"])
        let coordinator = try #require(environment.capture as? CaptureCoordinator)
        let original = environment.preferences.saveAt1x
        environment.preferences.saveAt1x = !original
        #expect(coordinator.preferences.saveAt1x == !original)
        environment.preferences.saveAt1x = original
        #expect(coordinator.windows === environment.windows)
        #expect(coordinator.alerts === environment.alerts)
        #expect(coordinator.exporter is ExportService)
    }

    @Test func permissionOverrideReachesTheCoordinator() throws {
        let environment = live(["App", "-UITestPermission", "denied"])
        let coordinator = try #require(environment.capture as? CaptureCoordinator)
        #expect(!coordinator.permission.isGranted)
        #expect(environment.permission is StubPermissionChecker)
    }

    #if DEBUG
    @Test func fakeCaptureArgumentSelectsTheFakeProvider() throws {
        let coordinator = try #require(live(Self.FAKE_CAPTURE_GRANTED).capture as? CaptureCoordinator)
        #expect(coordinator.provider is FakeCaptureProvider)
    }
    #endif

    @Test func withoutFakeCaptureTheProviderIsScreenCaptureKit() throws {
        let coordinator = try #require(live().capture as? CaptureCoordinator)
        #expect(coordinator.provider is LiveCaptureProvider)
    }
}
