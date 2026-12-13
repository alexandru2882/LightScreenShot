import CoreGraphics
import Testing
@testable import Core

@Suite struct CaptureExclusionTests {
    private let ownBundle = "com.example.lightscreenshot"
    private let statusLayer = 25
    private let normalLayer = 0

    @Test func excludesOwnWindowsButKeepsStatusItem() {
        // Arrange
        let preferences = WindowCandidate(windowID: 1, owningBundleID: ownBundle, windowLayer: normalLayer)
        let statusItem = WindowCandidate(windowID: 2, owningBundleID: ownBundle, windowLayer: statusLayer)
        let about = WindowCandidate(windowID: 3, owningBundleID: ownBundle, windowLayer: 3)
        let otherApp = WindowCandidate(windowID: 4, owningBundleID: "com.apple.finder", windowLayer: normalLayer)
        let otherStatus = WindowCandidate(windowID: 5, owningBundleID: "com.other", windowLayer: statusLayer)
        let windows = [preferences, statusItem, about, otherApp, otherStatus]

        // Act
        let excluded = CaptureExclusion.windowsToExclude(windows, bundleID: ownBundle, statusItemLayer: statusLayer)

        // Assert
        #expect(excluded == [preferences, about])
    }

    @Test func windowsWithoutOwningBundleAreKept() {
        let orphan = WindowCandidate(windowID: 9, owningBundleID: nil, windowLayer: normalLayer)
        #expect(CaptureExclusion.windowsToExclude([orphan], bundleID: ownBundle, statusItemLayer: statusLayer).isEmpty)
    }

    @Test func emptyBundleIDExcludesNothing() {
        let unnamed = WindowCandidate(windowID: 7, owningBundleID: "", windowLayer: normalLayer)
        #expect(CaptureExclusion.windowsToExclude([unnamed], bundleID: "", statusItemLayer: statusLayer).isEmpty)
    }

    @Test func emptyInputReturnsEmpty() {
        #expect(CaptureExclusion.windowsToExclude([], bundleID: ownBundle, statusItemLayer: statusLayer).isEmpty)
    }
}
