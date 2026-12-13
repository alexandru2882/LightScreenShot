import AppKit
import Core

/// The screens a capture covers right now.
protocol ScreenListing: AnyObject {
    func currentScreens() -> [ScreenDescriptor]
}

/// `NSScreen.screens`, matched to displays by `NSScreenNumber` (== `SCDisplay.displayID`, plan §4.2).
final class LiveScreenListing: ScreenListing {
    static let SCREEN_NUMBER_KEY = NSDeviceDescriptionKey("NSScreenNumber")

    func currentScreens() -> [ScreenDescriptor] {
        NSScreen.screens.compactMap(Self.descriptor(for:))
    }

    static func descriptor(for screen: NSScreen) -> ScreenDescriptor? {
        guard let id = displayID(of: screen) else { return nil }
        return ScreenDescriptor(displayID: id, frame: screen.frame)
    }

    static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[SCREEN_NUMBER_KEY] as? NSNumber)?.uint32Value
    }

    /// Colour space name of every screen, for the capture configuration (plan §4.2, §4.9.4).
    static func colorSpaceNames() -> [CGDirectDisplayID: String] {
        var names: [CGDirectDisplayID: String] = [:]
        for screen in NSScreen.screens {
            guard let id = displayID(of: screen), let name = screen.colorSpace?.cgColorSpace?.name else { continue }
            names[id] = name as String
        }
        return names
    }
}
