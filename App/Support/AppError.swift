import Core
import Foundation

/// Every failure the user can see (plan §3.11). `userMessage` is the alert's short text,
/// `alertDetail` the optional informative text, `logDescription` the detailed log line.
nonisolated enum AppError: Error {
    case permissionDenied
    case noDisplays
    case displayNotFound
    case captureFailed(underlying: any Error)
    case captureTimedOut
    case emptySelection
    case encodeFailed
    case writeFailed(url: URL, underlying: any Error)
    case printFailed
    case launchAtLoginFailed(underlying: any Error)

    /// Upper bound for `userMessage`, so alerts stay short.
    static let MAX_USER_MESSAGE_LENGTH = 120

    /// Permission problems route to onboarding, never to an alert.
    var isPermissionProblem: Bool {
        if case .permissionDenied = self { return true }
        return false
    }
}

// MARK: - Messages

extension AppError {
    var userMessage: String {
        switch self {
        case .permissionDenied: "Screen Recording access is needed to take screenshots."
        case .noDisplays: "Couldn't find a display to capture."
        case .displayNotFound: "The display changed during the capture. Please try again."
        case .captureFailed: "Couldn't capture the screen. Please try again."
        case .captureTimedOut: "Capturing the screen took too long. Please try again."
        case .emptySelection: "The selection is empty. Select an area and try again."
        case .encodeFailed: "Couldn't create the image. Please try again."
        case .writeFailed: "Couldn't save the screenshot. The disk may be full or the folder isn't writable."
        case .printFailed: "Couldn't print the screenshot."
        case .launchAtLoginFailed: "Couldn't change the login item. Try again in System Settings › General › Login Items."
        }
    }

    /// Informative text for the alert: file name and reason, never in `userMessage`.
    var alertDetail: String? {
        switch self {
        case .writeFailed(let url, let underlying):
            "\(url.lastPathComponent): \(Self.reason(underlying))"
        case .captureFailed(let underlying), .launchAtLoginFailed(let underlying):
            Self.reason(underlying)
        default:
            nil
        }
    }

    var logDescription: String {
        switch self {
        case .captureFailed(let underlying): "\(caseName): \(String(describing: underlying))"
        case .writeFailed(let url, let underlying): "\(caseName) at \(url.path): \(String(describing: underlying))"
        case .launchAtLoginFailed(let underlying): "\(caseName): \(String(describing: underlying))"
        default: caseName
        }
    }

    /// The case name without payload, for logs and tests.
    var caseName: String {
        switch self {
        case .permissionDenied: "permissionDenied"
        case .noDisplays: "noDisplays"
        case .displayNotFound: "displayNotFound"
        case .captureFailed: "captureFailed"
        case .captureTimedOut: "captureTimedOut"
        case .emptySelection: "emptySelection"
        case .encodeFailed: "encodeFailed"
        case .writeFailed: "writeFailed"
        case .printFailed: "printFailed"
        case .launchAtLoginFailed: "launchAtLoginFailed"
        }
    }

    private static func reason(_ error: any Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? String(describing: error)
    }
}

// MARK: - Mapping from Core errors

extension AppError {
    init(_ error: CaptureError) {
        switch error {
        case .permissionDenied: self = .permissionDenied
        case .noDisplays: self = .noDisplays
        case .displayNotFound: self = .displayNotFound
        case .timedOut: self = .captureTimedOut
        case .captureFailed: self = .captureFailed(underlying: error)
        }
    }

    init(_ error: FlattenError) {
        switch error {
        case .emptySelection: self = .emptySelection
        case .contextCreationFailed, .imageCreationFailed: self = .encodeFailed
        }
    }

    init(_ error: EncodeError) {
        self = .encodeFailed
    }

    /// Maps a known error type; anything else goes through `fallback`.
    static func wrapping(_ error: any Error, fallback: (any Error) -> AppError) -> AppError {
        switch error {
        case let error as AppError: error
        case let error as CaptureError: AppError(error)
        case let error as FlattenError: AppError(error)
        case let error as EncodeError: AppError(error)
        default: fallback(error)
        }
    }
}
