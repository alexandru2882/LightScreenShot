import Foundation

/// Typed access to the stored preferences over an injected `UserDefaults` (plan §3.9, §6.2).
///
/// Reads never trust the stored data: a missing or wrongly typed value falls back to its
/// default, numbers out of range are clamped. Setters are `nonmutating`: the store itself is
/// an immutable value; only the underlying `UserDefaults` changes. The capture hotkey is not
/// stored here (KeyboardShortcuts owns `PreferenceKeys.captureShortcut`).
public struct PreferencesStore: Sendable {
    // UserDefaults is documented thread-safe but not annotated Sendable in this SDK;
    // exempt only this immutable reference from the check.
    nonisolated(unsafe) private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Registers the defaults (volatile registration domain, nothing is persisted).
    public func registerDefaults() {
        defaults.register(defaults: [
            PreferenceKeys.imageFormat: PreferenceDefaults.imageFormat.rawValue,
            PreferenceKeys.jpegQuality: PreferenceDefaults.jpegQuality,
            PreferenceKeys.saveAt1x: PreferenceDefaults.saveAt1x,
            PreferenceKeys.annotationColor: PreferenceDefaults.annotationColor.hexRGBA,
            PreferenceKeys.showShareButton: PreferenceDefaults.showShareButton,
            PreferenceKeys.hasCompletedOnboarding: PreferenceDefaults.hasCompletedOnboarding,
            PreferenceKeys.prefsSchemaVersion: PreferenceDefaults.prefsSchemaVersion,
        ])
    }

    public var imageFormat: StoredImageFormat {
        get {
            let raw = defaults.object(forKey: PreferenceKeys.imageFormat) as? String
            return raw.flatMap(StoredImageFormat.init(rawValue:)) ?? PreferenceDefaults.imageFormat
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: PreferenceKeys.imageFormat) }
    }

    /// JPEG quality in 0.1…1.0; non-finite values read as the default.
    public var jpegQuality: Double {
        get { Self.sanitizedQuality(defaults.object(forKey: PreferenceKeys.jpegQuality) as? Double) }
        nonmutating set { defaults.set(Self.sanitizedQuality(newValue), forKey: PreferenceKeys.jpegQuality) }
    }

    /// The stored format and quality as the Export module's `ImageFormat` (read-only bridge).
    public var exportFormat: ImageFormat {
        switch imageFormat {
        case .png: .png
        case .jpeg: .jpeg(quality: jpegQuality)
        }
    }

    /// The stored "Save at 1x" choice as the Export module's `OutputScale`.
    public var outputScale: OutputScale {
        saveAt1x ? .oneX : .native
    }

    public var saveAt1x: Bool {
        get { bool(PreferenceKeys.saveAt1x, default: PreferenceDefaults.saveAt1x) }
        nonmutating set { defaults.set(newValue, forKey: PreferenceKeys.saveAt1x) }
    }

    /// Stored as `"#RRGGBBAA"`; unparsable values read as default red.
    public var annotationColor: RGBAColor {
        get {
            let raw = defaults.object(forKey: PreferenceKeys.annotationColor) as? String
            return raw.flatMap(RGBAColor.init(hexRGBA:)) ?? PreferenceDefaults.annotationColor
        }
        nonmutating set { defaults.set(newValue.hexRGBA, forKey: PreferenceKeys.annotationColor) }
    }

    public var showShareButton: Bool {
        get { bool(PreferenceKeys.showShareButton, default: PreferenceDefaults.showShareButton) }
        nonmutating set { defaults.set(newValue, forKey: PreferenceKeys.showShareButton) }
    }

    public var hasCompletedOnboarding: Bool {
        get { bool(PreferenceKeys.hasCompletedOnboarding, default: PreferenceDefaults.hasCompletedOnboarding) }
        nonmutating set { defaults.set(newValue, forKey: PreferenceKeys.hasCompletedOnboarding) }
    }

    /// Schema version, >= 1; anything else reads as the default.
    public var prefsSchemaVersion: Int {
        get {
            let raw = defaults.object(forKey: PreferenceKeys.prefsSchemaVersion) as? Int
            guard let raw, raw >= PreferenceDefaults.prefsSchemaVersion else {
                return PreferenceDefaults.prefsSchemaVersion
            }
            return raw
        }
        nonmutating set { defaults.set(newValue, forKey: PreferenceKeys.prefsSchemaVersion) }
    }

    private func bool(_ key: String, default fallback: Bool) -> Bool {
        defaults.object(forKey: key) as? Bool ?? fallback
    }

    private static func sanitizedQuality(_ value: Double?) -> Double {
        guard let value, value.isFinite else { return PreferenceDefaults.jpegQuality }
        return value.clamped(to: PreferenceDefaults.JPEG_QUALITY_RANGE)
    }
}
