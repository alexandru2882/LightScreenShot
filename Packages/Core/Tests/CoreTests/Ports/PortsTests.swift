import Foundation
import Testing
@testable import Core

private struct FixedClock: Clock {
    let now: Date
}

private struct FakePermission: ScreenPermissionChecking {
    let isGranted: Bool
    func request() {}
}

private struct FakeLaunchAtLogin: LaunchAtLoginControlling {
    struct Failure: Error {}
    let status: LaunchAtLoginStatus
    func setEnabled(_ enabled: Bool) throws {
        if enabled && status == .notFound { throw Failure() }
    }
}

@MainActor private struct FakePasteboard: PasteboardWriting {
    func write(png: Data, tiff: Data) throws {}
}

@MainActor private struct FakeRelauncher: Relaunching {
    struct Failure: Error {}
    let shouldFail: Bool
    func relaunch() async throws {
        if shouldFail { throw Failure() }
    }
}

@Suite struct PortsTests {
    @Test func systemClockReturnsCurrentDate() {
        let before = Date()
        let now = SystemClock().now
        let after = Date()
        #expect(now >= before && now <= after)
    }

    @Test func clockCanBeFaked() {
        let clock: any Clock = FixedClock(now: Date(timeIntervalSince1970: 0))
        #expect(clock.now == Date(timeIntervalSince1970: 0))
    }

    @Test func fakesConformToPorts() throws {
        let permission: any ScreenPermissionChecking = FakePermission(isGranted: true)
        permission.request()
        #expect(permission.isGranted)
        let login: any LaunchAtLoginControlling = FakeLaunchAtLogin(status: .notFound)
        #expect(throws: FakeLaunchAtLogin.Failure.self) { try login.setEnabled(true) }
        try login.setEnabled(false)
        #expect(LaunchAtLoginStatus.allCases.count == 4)
    }

    @MainActor @Test func mainActorPortsCanBeFaked() async throws {
        let pasteboard: any PasteboardWriting = FakePasteboard()
        try pasteboard.write(png: Data(), tiff: Data())
        let ok: any Relaunching = FakeRelauncher(shouldFail: false)
        try await ok.relaunch()
        let failing: any Relaunching = FakeRelauncher(shouldFail: true)
        await #expect(throws: FakeRelauncher.Failure.self) { try await failing.relaunch() }
    }
}
