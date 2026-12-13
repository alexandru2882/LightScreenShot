import Foundation
import Testing
@testable import Core

/// Runs `body` with a store over a fresh, uniquely named defaults suite and removes the suite afterwards.
private func withStore(_ body: (PreferencesStore, UserDefaults) throws -> Void) throws {
    let suiteName = "PreferencesStoreTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }
    try body(PreferencesStore(defaults: defaults), defaults)
}

@Suite struct PreferencesStoreTests {
    @Test func defaultsRegistered() throws {
        try withStore { store, defaults in
            store.registerDefaults()
            #expect(store.imageFormat == .png)
            #expect(store.jpegQuality == 0.9)
            #expect(store.saveAt1x == false)
            #expect(store.showShareButton == false)
            #expect(store.hasCompletedOnboarding == false)
            #expect(store.annotationColor == .defaultRed)
            #expect(store.prefsSchemaVersion == 1)
            #expect(defaults.string(forKey: PreferenceKeys.imageFormat) == "png")
            #expect(defaults.string(forKey: PreferenceKeys.annotationColor) == "#FF0000FF")
        }
    }

    @Test func unregisteredReadsReturnDefaults() throws {
        try withStore { store, _ in
            #expect(store.imageFormat == .png)
            #expect(store.jpegQuality == 0.9)
            #expect(store.annotationColor == .defaultRed)
            #expect(store.prefsSchemaVersion == 1)
            #expect(store.saveAt1x == false)
        }
    }

    @Test func invalidStoredValuesFallBackToDefaults() throws {
        try withStore { store, defaults in
            store.registerDefaults()
            defaults.set("gif", forKey: PreferenceKeys.imageFormat)
            defaults.set("loud", forKey: PreferenceKeys.jpegQuality)
            defaults.set("maybe", forKey: PreferenceKeys.saveAt1x)
            defaults.set("#XYZ", forKey: PreferenceKeys.annotationColor)
            defaults.set(42, forKey: PreferenceKeys.showShareButton)
            defaults.set([1], forKey: PreferenceKeys.hasCompletedOnboarding)
            defaults.set(0, forKey: PreferenceKeys.prefsSchemaVersion)
            #expect(store.imageFormat == .png)
            #expect(store.jpegQuality == 0.9)
            #expect(store.saveAt1x == false)
            #expect(store.annotationColor == .defaultRed)
            #expect(store.showShareButton == false)
            #expect(store.hasCompletedOnboarding == false)
            #expect(store.prefsSchemaVersion == 1)
        }
    }

    @Test func outOfRangeQualityIsClamped() throws {
        try withStore { store, defaults in
            defaults.set(5.0, forKey: PreferenceKeys.jpegQuality)
            #expect(store.jpegQuality == 1.0)
            defaults.set(0.0, forKey: PreferenceKeys.jpegQuality)
            #expect(store.jpegQuality == 0.1)
            defaults.set(Double.nan, forKey: PreferenceKeys.jpegQuality)
            #expect(store.jpegQuality == 0.9)
            store.jpegQuality = 3
            #expect(defaults.double(forKey: PreferenceKeys.jpegQuality) == 1.0)
            store.jpegQuality = .nan
            #expect(store.jpegQuality == 0.9)
        }
    }

    @Test func colorRoundTripsAsHexRGBA() throws {
        try withStore { store, defaults in
            let color = RGBAColor(red: 0, green: 128.0 / 255, blue: 1, alpha: 51.0 / 255)
            store.annotationColor = color
            #expect(defaults.string(forKey: PreferenceKeys.annotationColor) == "#0080FF33")
            #expect(store.annotationColor == color)
            defaults.set("#00ff0080", forKey: PreferenceKeys.annotationColor)
            #expect(store.annotationColor.hexRGBA == "#00FF0080")
        }
    }

    @Test func settersPersistValues() throws {
        try withStore { store, defaults in
            store.imageFormat = .jpeg
            store.jpegQuality = 0.5
            store.saveAt1x = true
            store.showShareButton = true
            store.hasCompletedOnboarding = true
            store.prefsSchemaVersion = 2
            #expect(defaults.string(forKey: PreferenceKeys.imageFormat) == "jpeg")
            #expect(store.imageFormat == .jpeg)
            #expect(store.jpegQuality == 0.5)
            #expect(store.saveAt1x)
            #expect(store.showShareButton)
            #expect(store.hasCompletedOnboarding)
            #expect(store.prefsSchemaVersion == 2)
            store.prefsSchemaVersion = -3
            #expect(store.prefsSchemaVersion == 1)
        }
    }

    @Test func bridgesToExportTypes() throws {
        try withStore { store, _ in
            #expect(store.exportFormat == .png)
            #expect(store.outputScale == .native)
            store.imageFormat = .jpeg
            store.jpegQuality = 0.4
            store.saveAt1x = true
            #expect(store.exportFormat == .jpeg(quality: 0.4))
            #expect(store.outputScale == .oneX)
        }
    }

    @Test func defaultsMatchExportConstants() {
        #expect(PreferenceDefaults.jpegQuality == ImageFormat.DEFAULT_JPEG_QUALITY)
        #expect(PreferenceDefaults.JPEG_QUALITY_RANGE == ImageFormat.JPEG_QUALITY_RANGE)
    }

    @Test func storesShareTheSameDefaults() throws {
        try withStore { store, defaults in
            let other = PreferencesStore(defaults: defaults)
            store.saveAt1x = true
            #expect(other.saveAt1x)
        }
    }

    @Test func hotkeyKeyNameMatchesLibrary() {
        #expect(PreferenceKeys.captureShortcut == "KeyboardShortcuts_captureScreenshot")
        #expect(PreferenceKeys.captureShortcutName == "captureScreenshot")
    }
}

@Suite struct RGBAColorHexTests {
    @Test func parsesValidHex() {
        #expect(RGBAColor(hexRGBA: "#FF0000FF") == .defaultRed)
        #expect(RGBAColor(hexRGBA: "#ffffff00") == RGBAColor(red: 1, green: 1, blue: 1, alpha: 0))
    }

    @Test(arguments: ["", "FF0000FF", "#FF0000", "#FF0000FFF", "#GG0000FF", "#+F0000FF", "#FF 000FF", "#ＦF0000FF"])
    func rejectsInvalidHex(_ text: String) {
        #expect(RGBAColor(hexRGBA: text) == nil)
    }

    @Test func formatsRoundedComponents() {
        #expect(RGBAColor(red: 0.5, green: 0, blue: 0.999, alpha: 1).hexRGBA == "#8000FFFF")
    }
}
