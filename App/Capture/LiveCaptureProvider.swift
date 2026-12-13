import AppKit
import Core
@preconcurrency import ScreenCaptureKit

/// ScreenCaptureKit capture of every display (plan §4.2): own windows excluded except the status
/// item (E2, `CaptureExclusion`), no cursor, native pixel size, display colour space.
/// The coordinator races this against `CAPTURE_TIMEOUT`.
nonisolated struct LiveCaptureProvider: ScreenCaptureProviding {
    static let SC_STREAM_ERROR_DOMAIN = SCStreamErrorDomain
    static let USER_DECLINED_CODE = SCStreamError.Code.userDeclined.rawValue
    /// The status-bar window layer; windows on it are kept in the capture (E2).
    static var statusItemLayer: Int { Int(CGWindowLevelForKey(.statusWindow)) }

    let bundleID: String

    func captureAll(_ screens: [ScreenDescriptor]) async throws -> [CapturedDisplay] {
        do {
            return try await captureAllUnmapped(screens)
        } catch {
            throw Self.mapped(error)
        }
    }

    /// One child task per display; each reads the shareable content itself so no ScreenCaptureKit
    /// object crosses task boundaries.
    private func captureAllUnmapped(_ screens: [ScreenDescriptor]) async throws -> [CapturedDisplay] {
        guard !screens.isEmpty else { throw CaptureError.noDisplays }
        let colorSpaces = await MainActor.run { LiveScreenListing.colorSpaceNames() }
        let bundleID = bundleID
        return try await withThrowingTaskGroup(of: CapturedDisplay.self) { group in
            for screen in screens {
                let space = colorSpaces[screen.displayID]
                group.addTask { try await Self.capture(screen, bundleID: bundleID, colorSpace: space) }
            }
            var captured: [CGDirectDisplayID: CapturedDisplay] = [:]
            for try await result in group { captured[result.screen.displayID] = result }
            return screens.compactMap { captured[$0.displayID] }
        }
    }

    private static func capture(_ screen: ScreenDescriptor, bundleID: String, colorSpace: String?) async throws -> CapturedDisplay {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == screen.displayID }) else {
            throw CaptureError.displayNotFound(screen.displayID)
        }
        let filter = SCContentFilter(display: display, excludingWindows: windowsToExclude(content.windows, bundleID: bundleID))
        let info = SCShareableContent.info(for: filter)
        let size = pixelSize(contentRect: info.contentRect, pointPixelScale: CGFloat(info.pointPixelScale))
        let config = SCStreamConfiguration()
        config.width = Int(size.width)
        config.height = Int(size.height)
        config.captureResolution = .best
        config.showsCursor = false
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = colorSpaceName(colorSpace.map { $0 as CFString })
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        return CapturedDisplay(screen: screen, image: image)
    }

    /// Own windows except the status item (E2), via Core's `CaptureExclusion`.
    private static func windowsToExclude(_ windows: [SCWindow], bundleID: String) -> [SCWindow] {
        let candidates = windows.map {
            WindowCandidate(windowID: $0.windowID, owningBundleID: $0.owningApplication?.bundleIdentifier, windowLayer: $0.windowLayer)
        }
        let excluded = CaptureExclusion.windowsToExclude(candidates, bundleID: bundleID, statusItemLayer: statusItemLayer)
        let ids = Set(excluded.map(\.windowID))
        return windows.filter { ids.contains($0.windowID) }
    }

    // MARK: - Pure helpers (unit-tested)

    /// Native pixel size of a content rect in points.
    static func pixelSize(contentRect: CGRect, pointPixelScale: CGFloat) -> CGSize {
        CGSize(width: (contentRect.width * pointPixelScale).rounded(), height: (contentRect.height * pointPixelScale).rounded())
    }

    /// The display's colour space, sRGB when unknown (plan §4.2, §4.9.4).
    static func colorSpaceName(_ name: CFString?) -> CFString {
        name ?? CGColorSpace.sRGB
    }

    /// "User declined" → `.permissionDenied` (routes to onboarding); other errors → `.captureFailed`.
    static func mapped(_ error: any Error) -> CaptureError {
        if let error = error as? CaptureError { return error }
        let nsError = error as NSError
        if nsError.domain == SC_STREAM_ERROR_DOMAIN && nsError.code == USER_DECLINED_CODE {
            return .permissionDenied
        }
        return .captureFailed(nsError.localizedDescription)
    }
}
