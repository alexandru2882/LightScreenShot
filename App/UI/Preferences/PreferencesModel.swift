import Core
import Observation

/// State behind the Preferences form (plan §4.1, C9–C14, C18). Each edit writes through to
/// `PreferencesStore` at once; the shortcut itself is stored by the recorder.
@Observable
final class PreferencesModel {
    static let SHORTCUT_UNAVAILABLE_MESSAGE =
        "This shortcut couldn't be registered. Another app may be using it; choose a different one."

    var imageFormat: StoredImageFormat {
        didSet { preferences.imageFormat = imageFormat }
    }
    var jpegQuality: Double {
        didSet { preferences.jpegQuality = jpegQuality }
    }
    var saveAt1x: Bool {
        didSet { preferences.saveAt1x = saveAt1x }
    }
    var showShareButton: Bool {
        didSet { preferences.showShareButton = showShareButton }
    }
    /// Inline recorder message: a rejection (C7) or the registration warning (§3.11).
    private(set) var shortcutMessage: String?
    private(set) var isScreenRecordingGranted: Bool

    let loginItem: LoginItemModel

    @ObservationIgnored private let preferences: PreferencesStore
    @ObservationIgnored private let hotkey: any CaptureShortcutEditing
    @ObservationIgnored private let permission: any ScreenPermissionChecking
    @ObservationIgnored private let settings: any SystemSettingsOpening

    init(
        preferences: PreferencesStore,
        hotkey: any CaptureShortcutEditing,
        permission: any ScreenPermissionChecking,
        loginItem: LoginItemModel,
        settings: any SystemSettingsOpening
    ) {
        self.preferences = preferences
        self.hotkey = hotkey
        self.permission = permission
        self.loginItem = loginItem
        self.settings = settings
        imageFormat = preferences.imageFormat
        jpegQuality = preferences.jpegQuality
        saveAt1x = preferences.saveAt1x
        showShareButton = preferences.showShareButton
        isScreenRecordingGranted = permission.isGranted
        shortcutMessage = Self.registrationWarning(hotkey)
    }

    var isJPEGQualityEnabled: Bool { imageFormat == .jpeg }

    /// The recorder stored a new value (or cleared it).
    func shortcutRecorded() {
        switch hotkey.recorderDidChange() {
        case .accepted, .cleared: shortcutMessage = nil
        case .rejected(let message): shortcutMessage = message
        case .unavailable: shortcutMessage = Self.SHORTCUT_UNAVAILABLE_MESSAGE
        }
    }

    func openScreenRecordingSettings() {
        settings.openScreenRecordingSettings()
    }

    /// Re-reads live state when the window comes forward.
    func refresh() {
        isScreenRecordingGranted = permission.isGranted
        loginItem.refresh()
        if shortcutMessage == nil || shortcutMessage == Self.SHORTCUT_UNAVAILABLE_MESSAGE {
            shortcutMessage = Self.registrationWarning(hotkey)
        }
    }

    private static func registrationWarning(_ hotkey: any HotkeyService) -> String? {
        hotkey.shortcut != nil && !hotkey.isRegistered ? SHORTCUT_UNAVAILABLE_MESSAGE : nil
    }
}
