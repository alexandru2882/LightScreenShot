import Foundation
import Testing
@testable import ScreenshotApp

/// About window content (plan §2.4 D1–D3, §4.1, NR-9, NR-16).
@Suite("About")
@MainActor
struct AboutInfoTests {
    @Test func readsNameVersionBuildAndCopyrightFromTheBundle() {
        let info = AboutInfo(infoDictionary: [
            "CFBundleName": "LightScreenShot",
            "CFBundleShortVersionString": "1.2.0",
            "CFBundleVersion": "34",
            "NSHumanReadableCopyright": "Copyright © 2026",
        ])
        #expect(info.name == "LightScreenShot")
        #expect(info.versionLine == "Version 1.2.0 (build 34)")
        #expect(info.copyright == "Copyright © 2026")
    }

    @Test func missingKeysFallBackToPlaceholders() {
        let info = AboutInfo(infoDictionary: [:])
        #expect(info.name == AboutInfo.FALLBACK_NAME)
        #expect(info.versionLine == "Version \(AboutInfo.UNKNOWN) (build \(AboutInfo.UNKNOWN))")
        #expect(info.copyright.isEmpty)
    }

    @Test func liveBundleHasAVersion() {
        let info = AboutInfo(infoDictionary: Bundle.main.infoDictionary ?? [:])
        #expect(!info.versionLine.contains(AboutInfo.UNKNOWN))
    }

    @Test func acknowledgementsListKeyboardShortcutsUnderMIT() {
        let names = Acknowledgements.all.map(\.component)
        #expect(names == ["KeyboardShortcuts"])
        let notice = Acknowledgements.all[0]
        #expect(notice.license == "MIT License")
        #expect(notice.text.contains("Permission is hereby granted, free of charge"))
        #expect(notice.text.contains("Sindre Sorhus"))
    }

    @Test func aboutTextHasNoLinks() {
        let texts = Acknowledgements.all.map(\.text) + [AboutInfo.PRIVACY_LINE]
        for text in texts {
            #expect(!text.contains("://"))
            #expect(!text.contains("@"))
            #expect(!text.lowercased().contains("www."))
        }
        #expect(AboutInfo.PRIVACY_LINE == "No data leaves this Mac.")
    }
}
