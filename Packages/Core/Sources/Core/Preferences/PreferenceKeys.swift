/// `UserDefaults` key names (plan §3.9).
public enum PreferenceKeys {
    /// KeyboardShortcuts name of the capture hotkey; the library owns its storage.
    public static let captureShortcutName = "captureScreenshot"
    /// Defaults key the KeyboardShortcuts library writes for `captureShortcutName`. Not read or
    /// written by `PreferencesStore`; exposed for first-run seeding checks (plan C1).
    public static let captureShortcut = "KeyboardShortcuts_" + captureShortcutName
    public static let imageFormat = "imageFormat"
    public static let jpegQuality = "jpegQuality"
    public static let saveAt1x = "saveAt1x"
    public static let annotationColor = "annotationColor"
    public static let showShareButton = "showShareButton"
    public static let hasCompletedOnboarding = "hasCompletedOnboarding"
    public static let prefsSchemaVersion = "prefsSchemaVersion"
}

/// The stored "Image format" preference for Save and Share (plan §3.9). Raw values are the
/// strings written to `UserDefaults`.
public enum StoredImageFormat: String, CaseIterable, Sendable {
    case png
    case jpeg
}

/// Default values of the stored preferences (plan §3.9).
public enum PreferenceDefaults {
    public static let imageFormat = StoredImageFormat.png
    public static let jpegQuality = 0.9
    public static let JPEG_QUALITY_RANGE: ClosedRange<Double> = 0.1...1.0
    public static let saveAt1x = false
    public static let annotationColor = RGBAColor.defaultRed
    public static let showShareButton = false
    public static let hasCompletedOnboarding = false
    public static let prefsSchemaVersion = 1
}
