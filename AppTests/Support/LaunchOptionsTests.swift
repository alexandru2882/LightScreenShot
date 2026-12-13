import Testing
@testable import ScreenshotApp

@Suite("LaunchOptions")
struct LaunchOptionsTests {
    @Test func noArgumentsGivesStandardOptions() {
        let options = LaunchOptions.parse(arguments: ["/path/App"], environment: [:])
        #expect(options == .standard)
    }

    @Test func parsesEveryUITestArgument() {
        let options = LaunchOptions.parse(
            arguments: ["App", "-UITestFakeCapture", "-UITestPermission", "denied", "-UITestResetDefaults", "-UITestStartCapture"],
            environment: [:])
        #expect(options.useFakeCapture)
        #expect(options.permissionOverride == .denied)
        #expect(options.resetDefaults)
        #expect(options.startCapture)
    }

    @Test func stubLoginItemArgumentIsParsed() {
        #expect(LaunchOptions.parse(arguments: ["App", "-UITestStubLoginItem"], environment: [:]).stubLoginItem)
        #expect(!LaunchOptions.standard.stubLoginItem)
    }

    @Test func permissionGrantedIsParsed() {
        let options = LaunchOptions.parse(arguments: ["App", "-UITestPermission", "granted"], environment: [:])
        #expect(options.permissionOverride == .granted)
    }

    @Test(arguments: [["App", "-UITestPermission"], ["App", "-UITestPermission", "maybe"]])
    func invalidPermissionValueIsIgnored(arguments: [String]) {
        #expect(LaunchOptions.parse(arguments: arguments, environment: [:]).permissionOverride == nil)
    }

    @Test(arguments: ["XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier"])
    func detectsUnitTestHost(variable: String) {
        let options = LaunchOptions.parse(arguments: ["App"], environment: [variable: "x"])
        #expect(options.isHostedByUnitTests)
    }

    @Test func thisTestRunIsHostedByUnitTests() {
        #expect(LaunchOptions.current.isHostedByUnitTests)
    }
}
