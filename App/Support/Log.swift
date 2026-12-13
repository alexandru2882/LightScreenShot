import Foundation
import os

/// Local-only loggers (plan §3.11). Paths use `privacy: .private`; image data is never logged.
nonisolated enum Log {
    private static let SUBSYSTEM = Bundle.main.bundleIdentifier ?? "app"

    static let capture = Logger(subsystem: SUBSYSTEM, category: "capture")
    static let export = Logger(subsystem: SUBSYSTEM, category: "export")
    static let hotkey = Logger(subsystem: SUBSYSTEM, category: "hotkey")
    static let lifecycle = Logger(subsystem: SUBSYSTEM, category: "lifecycle")
}
