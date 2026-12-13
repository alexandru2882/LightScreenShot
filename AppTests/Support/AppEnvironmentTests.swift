import Core
import Foundation
import Testing
@testable import ScreenshotApp

@Suite("AppEnvironment")
struct AppEnvironmentTests {
    @Test func liveEnvironmentBuildsWithStubsAndIsIdle() {
        let environment = AppEnvironment.live(options: .standard)
        #expect(!environment.capture.isActive)
    }

    @Test(arguments: [(LaunchOptions.PermissionOverride.granted, true), (.denied, false)])
    func permissionOverrideIsHonoured(override: LaunchOptions.PermissionOverride, expected: Bool) {
        let options = LaunchOptions.parse(arguments: ["App", "-UITestPermission", override.rawValue], environment: [:])
        #expect(AppEnvironment.live(options: options).permission.isGranted == expected)
    }

    @Test func resetDefaultsUsesAFreshSuite() {
        let suite = AppEnvironment.UI_TEST_DEFAULTS_SUITE
        UserDefaults(suiteName: suite)?.set(true, forKey: PreferenceKeys.saveAt1x)
        let options = LaunchOptions.parse(arguments: ["App", "-UITestResetDefaults"], environment: [:])
        let defaults = AppEnvironment.makeDefaults(options: options)
        #expect(defaults !== UserDefaults.standard)
        // object(forKey:) would also see the process-wide registration domain; check the suite itself.
        #expect(defaults.persistentDomain(forName: suite)?.isEmpty ?? true)
    }

    @Test func standardOptionsUseStandardDefaults() {
        #expect(AppEnvironment.makeDefaults(options: .standard) === UserDefaults.standard)
    }
}
