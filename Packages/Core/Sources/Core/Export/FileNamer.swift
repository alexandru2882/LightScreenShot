import Foundation

/// Builds the default file name for Save and Share (plan §4.9.6, report §4.7):
/// `"Screenshot at MMM dd HH-mm-ss.<ext>"`.
///
/// The date is injected (callers pass `clock.now`), as are locale and time zone, so the
/// result is deterministic. Characters that are unsafe in a file name and could come from
/// a locale's month names (`:`, `/`, `\`, control and newline characters) become `-`.
/// Other punctuation such as the `.` in French "févr." is kept: it is valid in file names.
public enum FileNamer {
    public static let PREFIX = "Screenshot at "
    public static let DATE_FORMAT = "MMM dd HH-mm-ss"

    private static let REPLACEMENT: Character = "-"
    private static let unsafeCharacters: CharacterSet = CharacterSet(charactersIn: ":/\\")
        .union(.controlCharacters)
        .union(.newlines)

    public static func defaultName(at date: Date, format: ImageFormat, locale: Locale, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = DATE_FORMAT
        let stamp = sanitize(formatter.string(from: date))
        return "\(PREFIX)\(stamp).\(format.fileExtension)"
    }

    /// Replaces every unsafe file-name character with `-`.
    static func sanitize(_ text: String) -> String {
        let scalars = text.unicodeScalars.map { scalar in
            unsafeCharacters.contains(scalar) ? String(REPLACEMENT) : String(scalar)
        }
        return scalars.joined()
    }
}
