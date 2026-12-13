import Core
import Foundation
import Observation

/// Where the user is in granting Screen Recording access (plan §3.10, M8 acceptance).
enum PermissionStep: Equatable, Sendable {
    /// Not granted and not yet requested in this run: offer Grant Access.
    case notRequested
    /// Requested (denied, or granted but not effective until relaunch): settings + Quit & Reopen.
    case awaitingGrant
    case granted
}

/// A button the onboarding window offers.
enum OnboardingAction: Equatable, Sendable {
    case grantAccess
    case openSystemSettings
    case quitAndReopen
    case done
}

/// State and actions of the onboarding window (plan §4.1, §3.10, M7, M8): permission,
/// launch at login (always pre-checked, §10 #6) and the current hotkey.
@Observable
final class OnboardingModel {
    static let NO_HOTKEY_TEXT = "None — set one in Preferences"
    static let RELAUNCH_FAILED_MESSAGE = "Couldn't reopen \(AppIdentity.name) automatically."
    static let RELAUNCH_FAILED_DETAIL = "Quit the app and open it again to finish granting access."

    /// Collaborators that only perform side effects.
    struct Services {
        let settings: any SystemSettingsOpening
        let relauncher: any Relaunching
        let alerter: any MessageAlerting
    }

    private(set) var isGranted: Bool
    private(set) var hasRequested = false
    /// "Start at login" checkbox; registers on confirm.
    var startAtLogin = true
    /// Shown next to the checkbox when not running from an Applications folder.
    let showsInstallHint: Bool
    private(set) var hotkeyDescription: String
    let loginItem: LoginItemModel

    @ObservationIgnored private let permission: any ScreenPermissionChecking
    @ObservationIgnored private let preferences: PreferencesStore
    @ObservationIgnored private let services: Services
    /// Called after the user confirms; the presenter closes the window.
    @ObservationIgnored var onFinish: (@MainActor () -> Void)?

    init(
        permission: any ScreenPermissionChecking,
        loginItem: LoginItemModel,
        preferences: PreferencesStore,
        services: Services,
        bundleURL: URL,
        hotkeyShortcut: MenuShortcut?
    ) {
        self.permission = permission
        self.loginItem = loginItem
        self.preferences = preferences
        self.services = services
        self.isGranted = permission.isGranted
        self.showsInstallHint = !InstallLocation.isInApplicationsFolder(bundleURL)
        self.hotkeyDescription = hotkeyShortcut?.displayString ?? Self.NO_HOTKEY_TEXT
    }

    var permissionStep: PermissionStep {
        if isGranted { return .granted }
        return hasRequested ? .awaitingGrant : .notRequested
    }

    /// Enabled actions, primary first. Every state offers at least one way forward.
    var actions: [OnboardingAction] {
        switch permissionStep {
        case .notRequested: [.grantAccess, .openSystemSettings]
        case .awaitingGrant: [.openSystemSettings, .quitAndReopen]
        case .granted: [.done]
        }
    }

    func perform(_ action: OnboardingAction) {
        switch action {
        case .grantAccess: grantAccess()
        case .openSystemSettings: services.settings.openScreenRecordingSettings()
        case .quitAndReopen: Task { await quitAndReopen() }
        case .done: confirm()
        }
    }

    /// First call shows the system prompt; later calls deep-link to System Settings.
    func grantAccess() {
        guard hasRequested else {
            hasRequested = true
            permission.request()
            refresh()
            return
        }
        services.settings.openScreenRecordingSettings()
    }

    func quitAndReopen() async {
        do {
            try await services.relauncher.relaunch()
        } catch {
            services.alerter.showMessage(Self.RELAUNCH_FAILED_MESSAGE, detail: Self.RELAUNCH_FAILED_DETAIL)
        }
    }

    /// Registers the login item if checked, records completion and closes.
    func confirm() {
        if startAtLogin && !loginItem.isEnabled {
            loginItem.setEnabled(true)
        }
        preferences.hasCompletedOnboarding = true
        onFinish?()
    }

    /// Re-reads permission (the window was shown again, or the app became active).
    func refresh() {
        isGranted = permission.isGranted
        loginItem.refresh()
    }

    /// Shows the hotkey as it is now (it may change in Preferences while onboarding is open).
    func updateHotkey(_ shortcut: MenuShortcut?) {
        hotkeyDescription = shortcut?.displayString ?? Self.NO_HOTKEY_TEXT
    }
}
