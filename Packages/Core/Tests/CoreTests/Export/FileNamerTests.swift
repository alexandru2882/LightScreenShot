import Foundation
import Testing
@testable import Core

@Suite struct FileNamerTests {
    private static let posix = Locale(identifier: "en_US_POSIX")

    private static func utc() throws -> TimeZone {
        try #require(TimeZone(identifier: "UTC"))
    }

    /// 2026-<month>-05 14:07:09 UTC.
    private static func fixedDate(month: Int = 3) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try utc()
        let components = DateComponents(year: 2026, month: month, day: 5, hour: 14, minute: 7, second: 9)
        return try #require(calendar.date(from: components))
    }

    @Test func defaultNamePattern() throws {
        let name = FileNamer.defaultName(at: try Self.fixedDate(), format: .png, locale: Self.posix, timeZone: try Self.utc())
        #expect(name == "Screenshot at Mar 05 14-07-09.png")
    }

    @Test func jpegUsesJpgExtension() throws {
        let name = FileNamer.defaultName(
            at: try Self.fixedDate(), format: .jpeg(quality: 0.9), locale: Self.posix, timeZone: try Self.utc()
        )
        #expect(name == "Screenshot at Mar 05 14-07-09.jpg")
    }

    @Test func timeZoneIsApplied() throws {
        let plusOne = try #require(TimeZone(secondsFromGMT: 3600))
        let name = FileNamer.defaultName(at: try Self.fixedDate(), format: .png, locale: Self.posix, timeZone: plusOne)
        #expect(name == "Screenshot at Mar 05 15-07-09.png")
    }

    @Test func localeWithDottedMonthAbbreviationKeepsSafeName() throws {
        // French abbreviates February as "févr.".
        let name = FileNamer.defaultName(
            at: try Self.fixedDate(month: 2), format: .png, locale: Locale(identifier: "fr_FR"), timeZone: try Self.utc()
        )
        #expect(name.hasPrefix("Screenshot at "))
        #expect(name.hasSuffix(" 05 14-07-09.png"))
        #expect(name.contains("févr"))
        #expect(!name.contains(":") && !name.contains("/"))
    }

    @Test(arguments: ["en_US_POSIX", "fr_FR", "de_DE", "ja_JP", "ar_SA", "ru_RU", "zh_Hans_CN", "fi_FI"])
    func neverContainsPathOrColonCharacters(localeID: String) throws {
        for month in 1...12 {
            let name = FileNamer.defaultName(
                at: try Self.fixedDate(month: month),
                format: .png,
                locale: Locale(identifier: localeID),
                timeZone: try Self.utc()
            )
            #expect(!name.contains(":"))
            #expect(!name.contains("/"))
            #expect(!name.contains("\\"))
            #expect(name.hasSuffix(".png"))
        }
    }

    @Test func sanitizeReplacesUnsafeCharacters() {
        #expect(FileNamer.sanitize("a:b/c\\d\ne\u{0}f") == "a-b-c-d-e-f")
    }
}
