import AppKit

/// App lifecycle and top-level wiring (integrator-owned, see SEAMS.md).
/// Starts the shell services, routes hotkey / reopen / launch-argument triggers to the
/// capture coordinator, and shows onboarding when needed (plan §3.10, §4.1).
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let environment: AppEnvironment

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !environment.options.isHostedByUnitTests else {
            Log.lifecycle.info("hosting unit tests; services not started")
            return
        }
        startServices()
        if needsOnboarding {
            environment.windows.showOnboarding()
        }
        if environment.options.startCapture {
            environment.capture.requestCapture(from: .launchArgument)
        }
    }

    /// Opening the app again (Finder, Spotlight, `open`) takes a screenshot (report §2.2),
    /// except while onboarding is showing: then onboarding comes forward instead (A6).
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if environment.windows.isOnboardingVisible {
            environment.windows.showOnboarding()
        } else {
            environment.capture.requestCapture(from: .reopen)
        }
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        environment.statusItem.uninstall()
    }

    private func startServices() {
        environment.preferences.registerDefaults()
        environment.statusItem.install()
        let capture = environment.capture
        let statusItem = environment.statusItem
        environment.hotkey.start(
            onPress: { capture.requestCapture(from: .hotkey) },
            onChange: { statusItem.refresh() })
    }

    /// First run, or Screen Recording access missing (plan §4.1).
    private var needsOnboarding: Bool {
        !environment.permission.isGranted || !environment.preferences.hasCompletedOnboarding
    }
}
