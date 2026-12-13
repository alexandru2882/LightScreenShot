import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// Launch at login over a fake `LaunchAtLoginControlling` (plan M7, A11, §4.1, §10 #6).
@Suite("Login item")
@MainActor
struct LoginItemTests {
    private static let installedURL = URL(fileURLWithPath: "/Applications/LightScreenShot.app")
    private static let buildURL = URL(fileURLWithPath: "/Volumes/Work/build/DerivedData/Build/Products/Debug/LightScreenShot.app")

    private func makeOnboarding(
        bundleURL: URL, service: FakeLaunchAtLogin, preferences: PreferencesStore = TestDefaults.makeStore()
    ) -> OnboardingModel {
        let settings = RecordingSettingsOpener()
        return OnboardingModel(
            permission: FakePermissionChecker(isGranted: true),
            loginItem: LoginItemModel(service: service, settings: settings),
            preferences: preferences,
            services: OnboardingModel.Services(
                settings: settings, relauncher: RecordingRelauncher(), alerter: RecordingMessageAlerter()),
            bundleURL: bundleURL,
            hotkeyShortcut: nil)
    }

    @Test func onboardingConfirmRegistersWhenRunningFromApplications() {
        let service = FakeLaunchAtLogin()
        let preferences = TestDefaults.makeStore()
        let model = makeOnboarding(bundleURL: Self.installedURL, service: service, preferences: preferences)
        #expect(model.startAtLogin, "pre-checked (§10 #6)")
        #expect(!model.showsInstallHint)

        model.confirm()

        #expect(service.calls == [true])
        #expect(service.status == .enabled)
        #expect(preferences.hasCompletedOnboarding)
    }

    /// §10 #6 ("always pre-checked") supersedes M7's "starts unchecked": the box stays checked and
    /// a hint suggests installing first.
    @Test func notInApplicationsStaysPreCheckedWithHint() {
        let model = makeOnboarding(bundleURL: Self.buildURL, service: FakeLaunchAtLogin())
        #expect(model.startAtLogin)
        #expect(model.showsInstallHint)
    }

    @Test func uncheckedConfirmDoesNotRegister() {
        let service = FakeLaunchAtLogin()
        let model = makeOnboarding(bundleURL: Self.installedURL, service: service)
        model.startAtLogin = false
        model.confirm()
        #expect(service.calls.isEmpty)
    }

    @Test func confirmWhenAlreadyEnabledDoesNotRegisterAgain() {
        let service = FakeLaunchAtLogin(status: .enabled)
        makeOnboarding(bundleURL: Self.installedURL, service: service).confirm()
        #expect(service.calls.isEmpty)
    }

    @Test func requiresApprovalOpensSystemSettings() {
        let service = FakeLaunchAtLogin()
        service.statusAfterEnable = .requiresApproval
        let settings = RecordingSettingsOpener()
        let model = LoginItemModel(service: service, settings: settings)

        model.setEnabled(true)

        #expect(settings.opened == [.loginItems])
        #expect(model.message == LoginItemModel.REQUIRES_APPROVAL_MESSAGE)
    }

    @Test func toggleReflectsServiceStatusNotStoredBool() {
        let service = FakeLaunchAtLogin(status: .enabled)
        let model = LoginItemModel(service: service, settings: RecordingSettingsOpener())
        #expect(model.isEnabled)

        // Changed in System Settings while the app runs: the model follows the live status.
        service.status = .notRegistered
        model.refresh()
        #expect(!model.isEnabled)

        service.status = .enabled
        model.refresh()
        #expect(model.isEnabled)
    }

    @Test func togglingOffUnregisters() {
        let service = FakeLaunchAtLogin(status: .enabled)
        let model = LoginItemModel(service: service, settings: RecordingSettingsOpener())
        model.setEnabled(false)
        #expect(service.calls == [false])
        #expect(!model.isEnabled)
        #expect(model.message == nil)
    }

    @Test func failureShowsMessageAndKeepsLiveStatus() {
        let service = FakeLaunchAtLogin()
        service.shouldFail = true
        let model = LoginItemModel(service: service, settings: RecordingSettingsOpener())
        model.setEnabled(true)
        #expect(!model.isEnabled)
        #expect(model.message == AppError.launchAtLoginFailed(underlying: FakeLaunchAtLogin.Failure()).userMessage)
    }

    @Test func notFoundExplainsInstalling() {
        let model = LoginItemModel(service: FakeLaunchAtLogin(status: .notFound), settings: RecordingSettingsOpener())
        #expect(!model.isEnabled)
        #expect(model.message == LoginItemModel.NOT_FOUND_MESSAGE)
    }

    @Test(arguments: [
        ("/Applications/LightScreenShot.app", true),
        ("/Applications/Utilities/LightScreenShot.app", true),
        ("/" + "Users/someone/Applications/LightScreenShot.app", true),  // a home Applications folder
        ("/Volumes/LightScreenShot/LightScreenShot.app", false),
        ("/Volumes/Work/build/LightScreenShot.xcarchive/Products/Applications/LightScreenShot.app", false),
        ("/private/tmp/LightScreenShot.app", false),
    ])
    func installLocationDetectsApplicationsFolders(path: String, expected: Bool) {
        #expect(InstallLocation.isInApplicationsFolder(URL(fileURLWithPath: path)) == expected)
    }
}
