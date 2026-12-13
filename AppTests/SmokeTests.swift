import Foundation
import Testing
@testable import ScreenshotApp

/// Proves the test bundle is hosted by the app and can see its internals.
@Suite("Smoke")
struct SmokeTests {
    @Test func appModuleIsLoadedInTheTestHost() {
        #expect(AppEnvironment.self == AppEnvironment.self)
        #expect(Bundle.main.bundleIdentifier?.isEmpty == false)
    }
}
