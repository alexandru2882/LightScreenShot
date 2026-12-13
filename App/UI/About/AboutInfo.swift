import Foundation

/// What the About window shows, read from the bundle's Info.plist (plan §2.4 D1, §4.1).
struct AboutInfo: Equatable {
    static let FALLBACK_NAME = AppIdentity.FALLBACK_NAME
    static let UNKNOWN = "?"
    /// The one local line that replaces the original's external links (D2, NR-9).
    static let PRIVACY_LINE = "No data leaves this Mac."

    let name: String
    let versionLine: String
    let copyright: String

    init(infoDictionary: [String: Any]) {
        let string = { (key: String) in infoDictionary[key] as? String }
        name = string("CFBundleDisplayName") ?? string("CFBundleName") ?? Self.FALLBACK_NAME
        let version = string("CFBundleShortVersionString") ?? Self.UNKNOWN
        let build = string("CFBundleVersion") ?? Self.UNKNOWN
        versionLine = "Version \(version) (build \(build))"
        copyright = string("NSHumanReadableCopyright") ?? ""
    }
}

/// A third-party notice shown in About (plan NR-16, §3.2). Plain text only: no links.
struct Acknowledgement: Equatable, Identifiable {
    let component: String
    let license: String
    let text: String

    var id: String { component }
}

enum Acknowledgements {
    static let all: [Acknowledgement] = [keyboardShortcuts]

    /// KeyboardShortcuts licence (MIT). The author's e-mail and web address are omitted so the
    /// app ships no links (NR-9); the full file is in the project's LICENSES folder.
    private static let keyboardShortcuts = Acknowledgement(
        component: "KeyboardShortcuts",
        license: "MIT License",
        text: """
            Copyright (c) Sindre Sorhus

            Permission is hereby granted, free of charge, to any person obtaining a copy of this software \
            and associated documentation files (the "Software"), to deal in the Software without restriction, \
            including without limitation the rights to use, copy, modify, merge, publish, distribute, \
            sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is \
            furnished to do so, subject to the following conditions:

            The above copyright notice and this permission notice shall be included in all copies or \
            substantial portions of the Software.

            THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING \
            BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND \
            NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, \
            DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, \
            OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
            """)
}
