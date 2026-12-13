import AppKit
import Core
import SwiftUI

/// Opens Preferences, About and onboarding as plain `NSWindow`s hosting SwiftUI views
/// (plan §3.2, C9, D3). Each window is created once and brought forward on later calls; the
/// app activates but stays `.accessory`. Closing Preferences by any path (close button,
/// Cmd+W, app deactivation) re-asserts the hotkey (NR-1). When the app becomes active again,
/// open Preferences and onboarding re-read live status (changes made in System Settings, §4.1).
final class WindowPresenter: NSObject, WindowPresenting, NSWindowDelegate, MainMenuBuilder.Actions {
    /// Collaborators with production defaults; tests pass fakes.
    struct Services {
        var settings: any SystemSettingsOpening = SystemSettingsOpener()
        var relauncher: any Relaunching = AppRelauncher()
        var alerter: any MessageAlerting = AlertMessagePresenter()
        var activator: any AppActivating = NSAppActivator()
        var bundle: Bundle = .main
        var notificationCenter: NotificationCenter = .default
    }

    private let preferences: PreferencesStore
    private let permission: any ScreenPermissionChecking
    private let hotkey: any CaptureShortcutEditing
    private let services: Services
    private let loginItem: LoginItemModel
    private var resignObserver: NSObjectProtocol?
    private var activeObserver: NSObjectProtocol?

    private(set) var preferencesWindow: NSWindow?
    private(set) var aboutWindow: NSWindow?
    private(set) var onboardingWindow: NSWindow?
    private(set) var preferencesModel: PreferencesModel?
    private(set) var onboardingModel: OnboardingModel?

    init(
        preferences: PreferencesStore,
        permission: any ScreenPermissionChecking,
        launchAtLogin: any LaunchAtLoginControlling,
        hotkey: any CaptureShortcutEditing,
        services: Services = Services()
    ) {
        self.preferences = preferences
        self.permission = permission
        self.hotkey = hotkey
        self.services = services
        self.loginItem = LoginItemModel(service: launchAtLogin, settings: services.settings)
        super.init()
        observeDeactivation()
        observeActivation()
    }

    /// True while the onboarding window is on screen (reopen should not capture then, A6).
    var isOnboardingVisible: Bool { onboardingWindow?.isVisible ?? false }

    // MARK: WindowPresenting

    func showPreferences() {
        let model = preferencesModel ?? makePreferencesModel()
        preferencesModel = model
        model.refresh()
        let window = preferencesWindow ?? makeWindow(
            title: "Preferences", id: ShellAccessibilityID.preferencesWindow,
            content: PreferencesView(model: model))
        preferencesWindow = window
        present(window)
    }

    func showAbout() {
        let window = aboutWindow ?? makeWindow(
            title: "About \(AppIdentity.name)", id: ShellAccessibilityID.aboutWindow,
            content: AboutView(info: AboutInfo(infoDictionary: services.bundle.infoDictionary ?? [:])))
        aboutWindow = window
        present(window)
    }

    func showOnboarding() {
        let model = onboardingModel ?? makeOnboardingModel()
        onboardingModel = model
        model.refresh()
        model.updateHotkey(hotkey.shortcut)
        let window = onboardingWindow ?? makeWindow(
            title: "Welcome", id: ShellAccessibilityID.onboardingWindow, content: OnboardingView(model: model))
        onboardingWindow = window
        present(window)
    }

    // MARK: MainMenuBuilder.Actions

    @objc func showAboutFromMainMenu(_ sender: Any?) { showAbout() }

    @objc func showPreferencesFromMainMenu(_ sender: Any?) { showPreferences() }

    // MARK: NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === preferencesWindow else { return }
        hotkey.reassert()
    }

    // MARK: Private

    private func present(_ window: NSWindow) {
        installMainMenuIfNeeded()
        services.activator.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(title: String, id: NSUserInterfaceItemIdentifier, content: some View) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = title
        window.identifier = id
        window.setAccessibilityIdentifier(id.rawValue)
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }

    private func makePreferencesModel() -> PreferencesModel {
        PreferencesModel(
            preferences: preferences, hotkey: hotkey, permission: permission,
            loginItem: loginItem, settings: services.settings)
    }

    private func makeOnboardingModel() -> OnboardingModel {
        let model = OnboardingModel(
            permission: permission, loginItem: loginItem, preferences: preferences,
            services: OnboardingModel.Services(
                settings: services.settings, relauncher: services.relauncher, alerter: services.alerter),
            bundleURL: services.bundle.bundleURL,
            hotkeyShortcut: hotkey.shortcut)
        model.onFinish = { [weak self] in self?.onboardingWindow?.close() }
        return model
    }

    /// The accessory app never shows its main menu, but key equivalents in our windows need it (B10).
    private func installMainMenuIfNeeded() {
        guard NSApp.mainMenu == nil || NSApp.mainMenu?.items.isEmpty == true else { return }
        NSApp.mainMenu = MainMenuBuilder.makeMenu(appName: AppIdentity.name, target: self)
    }

    private func observeDeactivation() {
        resignObserver = services.notificationCenter.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.applicationDidResignActive() }
        }
    }

    private func observeActivation() {
        activeObserver = services.notificationCenter.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.applicationDidBecomeActive() }
        }
    }

    private func applicationDidBecomeActive() {
        if preferencesWindow?.isVisible == true { preferencesModel?.refresh() }
        if isOnboardingVisible { onboardingModel?.refresh() }
    }

    private func applicationDidResignActive() {
        guard preferencesWindow?.isVisible == true else { return }
        hotkey.reassert()
    }
}
