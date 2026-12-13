import Core
import AppKit
import Testing
@testable import ScreenshotApp

/// The pure parts of the ScreenCaptureKit adapter; the capture itself is covered by the manual smoke test.
@Suite("LiveCaptureProvider helpers")
struct LiveCaptureProviderTests {
    @Test func pixelSizeUsesPointPixelScaleRounded() {
        let size = LiveCaptureProvider.pixelSize(contentRect: CGRect(x: 0, y: 0, width: 1512, height: 982.5), pointPixelScale: 2)
        #expect(size.width == 3024)
        #expect(size.height == 1965)
    }

    @Test func statusItemLayerIsTheStatusWindowLevel() {
        #expect(LiveCaptureProvider.statusItemLayer == Int(CGWindowLevelForKey(.statusWindow)))
    }

    @Test func userDeclinedMapsToPermissionDenied() {
        let declined = NSError(domain: LiveCaptureProvider.SC_STREAM_ERROR_DOMAIN, code: LiveCaptureProvider.USER_DECLINED_CODE)
        #expect(LiveCaptureProvider.mapped(declined) == .permissionDenied)
        let other = NSError(domain: "x", code: 1)
        if case .captureFailed = LiveCaptureProvider.mapped(other) {} else { Issue.record("expected captureFailed") }
        #expect(LiveCaptureProvider.mapped(CaptureError.timedOut) == .timedOut)
    }

    @Test func colorSpaceFallsBackToSRGB() {
        #expect(LiveCaptureProvider.colorSpaceName(nil) == CGColorSpace.sRGB)
        #expect(LiveCaptureProvider.colorSpaceName(CGColorSpace.displayP3) == CGColorSpace.displayP3)
    }
}
