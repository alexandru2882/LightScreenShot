import AppKit
import Testing
@testable import ScreenshotApp

@Suite("AppDelegate wiring")
struct AppDelegateTests {
    private let launched = Notification(name: NSApplication.didFinishLaunchingNotification)

    @Test func launchInstallsStatusItemAndStartsHotkey() {
        let fakes = SeamFakes()
        AppDelegate(environment: fakes.environment()).applicationDidFinishLaunching(launched)
        #expect(fakes.statusItem.installCount == 1)
        #expect(fakes.hotkey.startCount == 1)
        #expect(fakes.capture.requests.isEmpty)
    }

    @Test func hotkeyPressRequestsCapture() {
        let fakes = SeamFakes()
        AppDelegate(environment: fakes.environment()).applicationDidFinishLaunching(launched)
        fakes.hotkey.press()
        #expect(fakes.capture.requests == [.hotkey])
    }

    @Test func hotkeyChangeRefreshesTheMenu() {
        let fakes = SeamFakes()
        AppDelegate(environment: fakes.environment()).applicationDidFinishLaunching(launched)
        fakes.hotkey.change()
        #expect(fakes.statusItem.refreshCount == 1)
    }

    @Test func reopenRequestsCapture() {
        let fakes = SeamFakes()
        let delegate = AppDelegate(environment: fakes.environment())
        _ = delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: false)
        #expect(fakes.capture.requests == [.reopen])
    }

    @Test func reopenWhileOnboardingIsVisibleShowsOnboardingInsteadOfCapturing() {
        let fakes = SeamFakes()
        fakes.windows.isOnboardingVisible = true
        let delegate = AppDelegate(environment: fakes.environment())
        let handled = delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: true)
        #expect(fakes.capture.requests.isEmpty)
        #expect(fakes.windows.shown == [.onboarding])
        #expect(handled == false)
    }

    @Test func startCaptureArgumentRequestsCaptureAtLaunch() {
        let fakes = SeamFakes()
        let options = LaunchOptions.parse(arguments: ["App", "-UITestStartCapture"], environment: [:])
        AppDelegate(environment: fakes.environment(options: options)).applicationDidFinishLaunching(launched)
        #expect(fakes.capture.requests == [.launchArgument])
    }

    @Test func missingPermissionShowsOnboardingAtLaunch() {
        let fakes = SeamFakes(permissionGranted: false)
        AppDelegate(environment: fakes.environment()).applicationDidFinishLaunching(launched)
        #expect(fakes.windows.shown == [.onboarding])
    }

    @Test func firstRunShowsOnboardingEvenWhenGranted() {
        let fakes = SeamFakes()
        fakes.preferences.hasCompletedOnboarding = false
        AppDelegate(environment: fakes.environment()).applicationDidFinishLaunching(launched)
        #expect(fakes.windows.shown == [.onboarding])
    }

    @Test func completedOnboardingWithPermissionShowsNoWindow() {
        let fakes = SeamFakes()
        fakes.preferences.hasCompletedOnboarding = true
        AppDelegate(environment: fakes.environment()).applicationDidFinishLaunching(launched)
        #expect(fakes.windows.shown.isEmpty)
    }

    @Test func unitTestHostStartsNothing() {
        let fakes = SeamFakes()
        let options = LaunchOptions.parse(arguments: ["App"], environment: ["XCTestBundlePath": "x"])
        AppDelegate(environment: fakes.environment(options: options)).applicationDidFinishLaunching(launched)
        #expect(fakes.statusItem.installCount == 0)
        #expect(fakes.hotkey.startCount == 0)
    }

    @Test func terminationRemovesStatusItem() {
        let fakes = SeamFakes()
        let delegate = AppDelegate(environment: fakes.environment())
        delegate.applicationDidFinishLaunching(launched)
        delegate.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification))
        #expect(fakes.statusItem.uninstallCount == 1)
    }
}
