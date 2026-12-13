import AppKit
import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// Screen Recording onboarding over a fake `ScreenPermissionChecking` (plan M8, §3.10).
@Suite("Permission flow", .serialized)
@MainActor
struct PermissionFlowTests {
    private let settings = RecordingSettingsOpener()
    private let relauncher = RecordingRelauncher()
    private let alerter = RecordingMessageAlerter()

    private func makeModel(permission: FakePermissionChecker) -> OnboardingModel {
        OnboardingModel(
            permission: permission,
            loginItem: LoginItemModel(service: FakeLaunchAtLogin(), settings: settings),
            preferences: TestDefaults.makeStore(),
            services: OnboardingModel.Services(settings: settings, relauncher: relauncher, alerter: alerter),
            bundleURL: URL(fileURLWithPath: "/Applications/LightScreenShot.app"),
            hotkeyShortcut: RecordedShortcut.cmdShift9.menuShortcut)
    }

    @Test func preflightGrantedSkipsOnboarding() {
        let fakes = SeamFakes(permissionGranted: true)
        fakes.preferences.hasCompletedOnboarding = true
        AppDelegate(environment: fakes.environment())
            .applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        #expect(fakes.windows.shown.isEmpty)
        #expect(makeModel(permission: FakePermissionChecker(isGranted: true)).permissionStep == .granted)
    }

    @Test func deniedShowsOnboardingWithOpenSettingsAction() throws {
        let fixture = PresenterFixture(permissionGranted: false)
        defer { fixture.closeAll() }

        fixture.presenter.showOnboarding()

        #expect(try #require(fixture.presenter.onboardingWindow).isVisible)
        #expect(fixture.presenter.isOnboardingVisible)
        let model = try #require(fixture.presenter.onboardingModel)
        #expect(model.permissionStep == .notRequested)
        #expect(model.actions.contains(.openSystemSettings))
        model.perform(.openSystemSettings)
        #expect(fixture.settings.opened == [.screenRecording])
    }

    @Test func requestCalledOnlyOnceThenDeepLink() {
        let permission = FakePermissionChecker(isGranted: false)
        let model = makeModel(permission: permission)

        model.perform(.grantAccess)
        #expect(permission.requestCount == 1)
        #expect(settings.opened.isEmpty)

        model.grantAccess()
        model.grantAccess()
        #expect(permission.requestCount == 1, "the system prompt is requested once")
        #expect(settings.opened == [.screenRecording, .screenRecording])
    }

    @Test func grantedNeedsRelaunchOffersQuitAndReopen() {
        let permission = FakePermissionChecker(isGranted: false)
        let model = makeModel(permission: permission)
        model.grantAccess()
        // Granted in System Settings, but the process still reports no access until relaunch.
        model.refresh()
        #expect(model.permissionStep == .awaitingGrant)
        #expect(model.actions.contains(.quitAndReopen))
        #expect(model.actions.contains(.openSystemSettings))
    }

    @Test func grantTakingEffectImmediatelyMovesToGranted() {
        let permission = FakePermissionChecker(isGranted: false, grantsOnRequest: true)
        let model = makeModel(permission: permission)
        model.grantAccess()
        #expect(model.permissionStep == .granted)
        #expect(model.actions == [.done])
    }

    @Test func everyPermissionStateOffersAnEnabledAction() {
        let neverAsked = makeModel(permission: FakePermissionChecker(isGranted: false))
        let denied = makeModel(permission: FakePermissionChecker(isGranted: false))
        denied.grantAccess()
        let granted = makeModel(permission: FakePermissionChecker(isGranted: true))
        for model in [neverAsked, denied, granted] {
            #expect(!model.actions.isEmpty, "\(model.permissionStep)")
        }
        #expect(neverAsked.actions.first == .grantAccess)
        #expect(denied.actions.first == .openSystemSettings)
    }

    @Test func doneConfirmsAndCloses() throws {
        let fixture = PresenterFixture(permissionGranted: true)
        defer { fixture.closeAll() }
        fixture.presenter.showOnboarding()
        let model = try #require(fixture.presenter.onboardingModel)
        model.perform(.done)
        #expect(fixture.preferences.hasCompletedOnboarding)
        #expect(!fixture.presenter.isOnboardingVisible)
    }

    @Test func captureDeclinedDuringSessionRoutesToOnboarding() throws {
        let fixture = PresenterFixture(permissionGranted: true)
        defer { fixture.closeAll() }
        fixture.presenter.showOnboarding()
        #expect(fixture.presenter.onboardingModel?.permissionStep == .granted)
        let window = fixture.presenter.onboardingWindow

        // The coordinator maps an SCK "declined" error to AppError.permissionDenied → showOnboarding().
        fixture.permission.isGranted = false
        fixture.presenter.showOnboarding()

        #expect(fixture.presenter.onboardingWindow === window, "the open window is reused")
        #expect(fixture.presenter.onboardingModel?.permissionStep == .notRequested)
        #expect(fixture.presenter.isOnboardingVisible)
    }

    @Test func onboardingShowsCurrentHotkey() {
        let model = makeModel(permission: FakePermissionChecker(isGranted: true))
        #expect(model.hotkeyDescription == "⇧⌘9")
    }

    @Test func onboardingWithoutHotkeySaysSo() {
        let model = OnboardingModel(
            permission: FakePermissionChecker(isGranted: true),
            loginItem: LoginItemModel(service: FakeLaunchAtLogin(), settings: settings),
            preferences: TestDefaults.makeStore(),
            services: OnboardingModel.Services(settings: settings, relauncher: relauncher, alerter: alerter),
            bundleURL: URL(fileURLWithPath: "/Applications/LightScreenShot.app"),
            hotkeyShortcut: nil)
        #expect(model.hotkeyDescription == OnboardingModel.NO_HOTKEY_TEXT)
    }
}

/// "Quit & Reopen" (plan §3.10, M8).
@Suite("Relaunch")
@MainActor
struct RelaunchTests {
    @Test func quitAndReopenOpensNewInstanceThenTerminates() async throws {
        let opener = RecordingApplicationOpener()
        let terminator = RecordingTerminator()
        let bundleURL = URL(fileURLWithPath: "/Applications/LightScreenShot.app")
        let relauncher = AppRelauncher(bundleURL: bundleURL, opener: opener, terminator: terminator)

        try await relauncher.relaunch()

        #expect(opener.opened.count == 1)
        #expect(opener.opened.first?.url == bundleURL)
        #expect(opener.opened.first?.newInstance == true)
        #expect(terminator.terminateCount == 1)
    }

    @Test func failedOpenThrowsAndDoesNotTerminate() async {
        let opener = RecordingApplicationOpener()
        opener.shouldFail = true
        let terminator = RecordingTerminator()
        let relauncher = AppRelauncher(
            bundleURL: URL(fileURLWithPath: "/Applications/LightScreenShot.app"), opener: opener, terminator: terminator)

        await #expect(throws: (any Error).self) { try await relauncher.relaunch() }
        #expect(terminator.terminateCount == 0)
    }

    @Test func onboardingQuitAndReopenUsesRelauncher() async {
        let relauncher = RecordingRelauncher()
        let alerter = RecordingMessageAlerter()
        let model = makeModel(relauncher: relauncher, alerter: alerter)
        await model.quitAndReopen()
        #expect(relauncher.relaunchCount == 1)
        #expect(alerter.messages.isEmpty)
    }

    @Test func relaunchErrorShowsAnAlert() async {
        let relauncher = RecordingRelauncher()
        relauncher.shouldFail = true
        let alerter = RecordingMessageAlerter()
        let model = makeModel(relauncher: relauncher, alerter: alerter)
        await model.quitAndReopen()
        #expect(alerter.messages == [OnboardingModel.RELAUNCH_FAILED_MESSAGE])
    }

    private func makeModel(relauncher: RecordingRelauncher, alerter: RecordingMessageAlerter) -> OnboardingModel {
        let settings = RecordingSettingsOpener()
        return OnboardingModel(
            permission: FakePermissionChecker(isGranted: false),
            loginItem: LoginItemModel(service: FakeLaunchAtLogin(), settings: settings),
            preferences: TestDefaults.makeStore(),
            services: OnboardingModel.Services(settings: settings, relauncher: relauncher, alerter: alerter),
            bundleURL: URL(fileURLWithPath: "/Applications/LightScreenShot.app"),
            hotkeyShortcut: nil)
    }
}
