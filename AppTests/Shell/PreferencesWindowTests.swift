import AppKit
import Core
import Testing
@testable import ScreenshotApp

/// Shared construction of a `WindowPresenter` over fakes.
@MainActor
struct PresenterFixture {
    let preferences = TestDefaults.makeStore()
    let permission: FakePermissionChecker
    let launchAtLogin = FakeLaunchAtLogin()
    let hotkey = FakeShortcutEditor()
    let settings = RecordingSettingsOpener()
    let relauncher = RecordingRelauncher()
    let alerter = RecordingMessageAlerter()
    let activator = RecordingActivator()
    let notifications = NotificationCenter()
    let presenter: WindowPresenter

    init(permissionGranted: Bool = true) {
        permission = FakePermissionChecker(isGranted: permissionGranted)
        presenter = WindowPresenter(
            preferences: preferences, permission: permission, launchAtLogin: launchAtLogin, hotkey: hotkey,
            services: WindowPresenter.Services(
                settings: settings, relauncher: relauncher, alerter: alerter, activator: activator,
                bundle: .main, notificationCenter: notifications))
    }

    func closeAll() {
        [presenter.preferencesWindow, presenter.aboutWindow, presenter.onboardingWindow].forEach { $0?.close() }
    }
}

/// NR-1: the hotkey stays registered while Preferences is open and after every close path.
@Suite("Preferences hotkey", .serialized)
@MainActor
struct PreferencesHotkeyTests {
    @Test func hotkeyRegisteredWhilePrefsOpenAndAfterAnyClose() throws {
        let fixture = PresenterFixture()
        defer { fixture.closeAll() }

        // Open: nothing pauses or unregisters the hotkey.
        fixture.presenter.showPreferences()
        #expect(fixture.hotkey.isRegistered)
        #expect(fixture.hotkey.reassertCount == 0)

        // 1. Close button.
        let window = try #require(fixture.presenter.preferencesWindow)
        window.performClose(nil)
        #expect(!window.isVisible)
        #expect(fixture.hotkey.reassertCount == 1)

        // 2. Cmd+W: the main menu's Close item sends performClose: to the window.
        fixture.presenter.showPreferences()
        let mainMenu = MainMenuBuilder.makeMenu(appName: "App", target: nil)
        let close = try #require(MenuConflictFinder.item(matching: MenuShortcut(keyEquivalent: "w", modifiers: .command), in: mainMenu))
        let action = try #require(close.action)
        #expect(NSApp.sendAction(action, to: window, from: close))
        #expect(!window.isVisible)
        #expect(fixture.hotkey.reassertCount == 2)

        // 3. App deactivation while Preferences is open.
        fixture.presenter.showPreferences()
        fixture.notifications.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        #expect(fixture.hotkey.reassertCount == 3)
        #expect(fixture.hotkey.isRegistered)
        #expect(fixture.hotkey.startCount == 0, "the presenter never restarts the hotkey service")
    }

    @Test func deactivationWithoutPreferencesDoesNothing() {
        let fixture = PresenterFixture()
        fixture.notifications.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        #expect(fixture.hotkey.reassertCount == 0)
    }
}

/// §4.1: open windows reflect live status after the user comes back from System Settings.
@Suite("Live status on reactivation", .serialized)
@MainActor
struct ReactivationRefreshTests {
    @Test func openPreferencesRereadsLoginItemAndPermissionWhenAppBecomesActive() throws {
        let fixture = PresenterFixture(permissionGranted: false)
        defer { fixture.closeAll() }
        fixture.launchAtLogin.status = .requiresApproval
        fixture.presenter.showPreferences()
        let model = try #require(fixture.presenter.preferencesModel)
        #expect(model.loginItem.message == LoginItemModel.REQUIRES_APPROVAL_MESSAGE)

        fixture.launchAtLogin.status = .enabled
        fixture.permission.isGranted = true
        fixture.notifications.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)

        #expect(model.loginItem.isEnabled)
        #expect(model.loginItem.message == nil)
        #expect(model.isScreenRecordingGranted)
    }

    @Test func openOnboardingRereadsPermissionWhenAppBecomesActive() throws {
        let fixture = PresenterFixture(permissionGranted: false)
        defer { fixture.closeAll() }
        fixture.presenter.showOnboarding()
        let model = try #require(fixture.presenter.onboardingModel)
        #expect(!model.isGranted)

        fixture.permission.isGranted = true
        fixture.notifications.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)

        #expect(model.isGranted)
    }

    @Test func closedWindowsAreNotRefreshed() throws {
        let fixture = PresenterFixture(permissionGranted: false)
        defer { fixture.closeAll() }
        fixture.presenter.showPreferences()
        let model = try #require(fixture.presenter.preferencesModel)
        try #require(fixture.presenter.preferencesWindow).close()

        fixture.permission.isGranted = true
        fixture.notifications.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)

        #expect(!model.isScreenRecordingGranted)
    }
}

/// D3: the app stays `.accessory` and activates for its windows.
@Suite("Preferences activation", .serialized)
@MainActor
struct PreferencesActivationTests {
    @Test func staysAccessoryWhilePrefsOpen() throws {
        let fixture = PresenterFixture()
        defer { fixture.closeAll() }
        let policyBefore = NSApp.activationPolicy()

        fixture.presenter.showPreferences()

        #expect(NSApp.activationPolicy() == policyBefore)
        #expect(NSApp.activationPolicy() == .accessory)
        #expect(fixture.activator.activateCount == 1)
        #expect(try #require(fixture.presenter.preferencesWindow).isVisible)
    }

    @Test func eachWindowIsReusedNotDuplicated() throws {
        let fixture = PresenterFixture()
        defer { fixture.closeAll() }
        fixture.presenter.showPreferences()
        fixture.presenter.showAbout()
        let prefs = try #require(fixture.presenter.preferencesWindow)
        let about = try #require(fixture.presenter.aboutWindow)

        fixture.presenter.showPreferences()
        fixture.presenter.showAbout()

        #expect(fixture.presenter.preferencesWindow === prefs)
        #expect(fixture.presenter.aboutWindow === about)
        #expect(NSApp.activationPolicy() == .accessory)
    }

    @Test func windowsHaveAccessibilityIdentifiers() throws {
        let fixture = PresenterFixture()
        defer { fixture.closeAll() }
        fixture.presenter.showPreferences()
        fixture.presenter.showAbout()
        fixture.presenter.showOnboarding()
        #expect(fixture.presenter.preferencesWindow?.identifier == ShellAccessibilityID.preferencesWindow)
        #expect(fixture.presenter.aboutWindow?.identifier == ShellAccessibilityID.aboutWindow)
        #expect(fixture.presenter.onboardingWindow?.identifier == ShellAccessibilityID.onboardingWindow)
    }

    @Test func installsMainMenuForTextEditingShortcuts() {
        let fixture = PresenterFixture()
        defer { fixture.closeAll() }
        fixture.presenter.showPreferences()
        let menu = NSApp.mainMenu
        for key in ["q", "w", "c", "v", "x", "a"] {
            #expect(MenuConflictFinder.item(matching: MenuShortcut(keyEquivalent: key, modifiers: .command), in: menu) != nil, "Cmd+\(key)")
        }
    }
}

/// The Preferences form model (plan §4.1, C9–C14).
@Suite("Preferences model")
@MainActor
struct PreferencesModelTests {
    private func makeModel(
        preferences: PreferencesStore = TestDefaults.makeStore(),
        hotkey: FakeShortcutEditor = FakeShortcutEditor(),
        permission: FakePermissionChecker = FakePermissionChecker(isGranted: true),
        settings: RecordingSettingsOpener = RecordingSettingsOpener()
    ) -> PreferencesModel {
        PreferencesModel(
            preferences: preferences, hotkey: hotkey, permission: permission,
            loginItem: LoginItemModel(service: FakeLaunchAtLogin(), settings: settings), settings: settings)
    }

    @Test func editsPersistToTheStore() {
        let store = TestDefaults.makeStore()
        let model = makeModel(preferences: store)
        model.imageFormat = .jpeg
        model.jpegQuality = 0.5
        model.saveAt1x = true
        model.showShareButton = true
        #expect(store.imageFormat == .jpeg)
        #expect(store.jpegQuality == 0.5)
        #expect(store.saveAt1x)
        #expect(store.showShareButton)
        #expect(store.exportFormat == .jpeg(quality: 0.5))
    }

    @Test func startsFromStoredValues() {
        let store = TestDefaults.makeStore()
        store.imageFormat = .jpeg
        store.saveAt1x = true
        let model = makeModel(preferences: store)
        #expect(model.imageFormat == .jpeg)
        #expect(model.saveAt1x)
        #expect(model.isJPEGQualityEnabled)
    }

    @Test func jpegQualityEnabledOnlyForJPEG() {
        let model = makeModel()
        #expect(!model.isJPEGQualityEnabled)
        model.imageFormat = .jpeg
        #expect(model.isJPEGQualityEnabled)
    }

    @Test func rejectedShortcutShowsInlineError() {
        let hotkey = FakeShortcutEditor()
        let model = makeModel(hotkey: hotkey)
        hotkey.nextResult = .rejected("Nope")
        model.shortcutRecorded()
        #expect(model.shortcutMessage == "Nope")

        hotkey.nextResult = .accepted
        model.shortcutRecorded()
        #expect(model.shortcutMessage == nil)
    }

    @Test func unregisteredHotkeyShowsWarning() {
        let hotkey = FakeShortcutEditor()
        hotkey.isRegistered = false
        let model = makeModel(hotkey: hotkey)
        #expect(model.shortcutMessage == PreferencesModel.SHORTCUT_UNAVAILABLE_MESSAGE)

        hotkey.nextResult = .unavailable
        model.shortcutRecorded()
        #expect(model.shortcutMessage == PreferencesModel.SHORTCUT_UNAVAILABLE_MESSAGE)
    }

    @Test func clearedShortcutShowsNoWarning() {
        let hotkey = FakeShortcutEditor()
        hotkey.isRegistered = false
        hotkey.shortcut = nil
        #expect(makeModel(hotkey: hotkey).shortcutMessage == nil)
    }

    @Test func screenRecordingRowReflectsPermissionAndOpensSettings() {
        let permission = FakePermissionChecker(isGranted: false)
        let settings = RecordingSettingsOpener()
        let model = makeModel(permission: permission, settings: settings)
        #expect(!model.isScreenRecordingGranted)

        model.openScreenRecordingSettings()
        #expect(settings.opened == [.screenRecording])

        permission.isGranted = true
        model.refresh()
        #expect(model.isScreenRecordingGranted)
    }
}
