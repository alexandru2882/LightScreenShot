import CoreGraphics

/// A screen as the capture layer sees it (plan §4.2).
public struct ScreenDescriptor: Sendable, Equatable {
    /// Equals `NSScreenNumber` and `SCDisplay.displayID`.
    public let displayID: CGDirectDisplayID
    /// Cocoa global points, bottom-left origin.
    public let frame: CGRect

    public init(displayID: CGDirectDisplayID, frame: CGRect) {
        self.displayID = displayID
        self.frame = frame
    }
}

/// One frozen display image.
public struct CapturedDisplay: Sendable {
    public let screen: ScreenDescriptor
    /// Native pixels, top-left origin.
    public let image: CGImage

    public init(screen: ScreenDescriptor, image: CGImage) {
        self.screen = screen
        self.image = image
    }

    /// Effective pixels per point, derived from the image (correct for scaled modes).
    public var scale: CGFloat {
        guard screen.frame.width > 0 else { return 1 }
        return CGFloat(image.width) / screen.frame.width
    }
}

public enum CaptureError: Error, Equatable, Sendable {
    case permissionDenied
    case noDisplays
    case displayNotFound(CGDirectDisplayID)
    case timedOut
    case captureFailed(String)
}

public protocol ScreenCaptureProviding: Sendable {
    func captureAll(_ screens: [ScreenDescriptor]) async throws -> [CapturedDisplay]
}
