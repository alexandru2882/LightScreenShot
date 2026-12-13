import AppKit

/// Accessibility identifiers of the Shell's windows and controls, used by AppUITests/Shell
/// (UI tests cannot import the app module, so they repeat these strings).
enum ShellAccessibilityID {
    static let statusItem = "shell.statusItem"

    static let preferencesWindow = NSUserInterfaceItemIdentifier("shell.preferencesWindow")
    static let aboutWindow = NSUserInterfaceItemIdentifier("shell.aboutWindow")
    static let onboardingWindow = NSUserInterfaceItemIdentifier("shell.onboardingWindow")

    static let shortcutRecorder = "prefs.shortcutRecorder"
    static let shortcutMessage = "prefs.shortcutMessage"
    static let imageFormat = "prefs.imageFormat"
    static let jpegQuality = "prefs.jpegQuality"
    static let saveAt1x = "prefs.saveAt1x"
    static let showShareButton = "prefs.showShareButton"
    static let launchAtLogin = "prefs.launchAtLogin"
    static let loginItemMessage = "prefs.loginItemMessage"
    static let screenRecordingStatus = "prefs.screenRecordingStatus"
    static let openScreenRecordingSettings = "prefs.openScreenRecordingSettings"

    static let aboutName = "about.name"
    static let aboutVersion = "about.version"
    static let aboutCopyright = "about.copyright"
    static let aboutPrivacy = "about.privacy"
    static let aboutLicences = "about.licences"

    static let onboardingPermissionStep = "onboarding.permissionStep"
    static let onboardingGrantAccess = "onboarding.grantAccess"
    static let onboardingOpenSettings = "onboarding.openSystemSettings"
    static let onboardingQuitAndReopen = "onboarding.quitAndReopen"
    static let onboardingLoginItemStep = "onboarding.loginItemStep"
    static let onboardingStartAtLogin = "onboarding.startAtLogin"
    static let onboardingInstallHint = "onboarding.installHint"
    static let onboardingHotkeyStep = "onboarding.hotkeyStep"
    static let onboardingDone = "onboarding.done"
}
