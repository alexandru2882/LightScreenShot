import AppKit
import Core

/// Opens an application bundle (`NSWorkspace`), as a port for tests.
protocol ApplicationOpening: AnyObject {
    func openApplication(at url: URL, createsNewInstance: Bool) async throws
}

final class WorkspaceApplicationOpener: ApplicationOpening {
    func openApplication(at url: URL, createsNewInstance: Bool) async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = createsNewInstance
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }
}

/// "Quit & Reopen" (plan §3.10): opens a new instance of this app, then terminates this one.
/// Throws, without terminating, when the new instance could not be opened.
final class AppRelauncher: Relaunching {
    private let bundleURL: URL
    private let opener: any ApplicationOpening
    private let terminator: any AppTerminating

    init(
        bundleURL: URL = Bundle.main.bundleURL,
        opener: any ApplicationOpening = WorkspaceApplicationOpener(),
        terminator: any AppTerminating = NSAppTerminator()
    ) {
        self.bundleURL = bundleURL
        self.opener = opener
        self.terminator = terminator
    }

    func relaunch() async throws {
        do {
            try await opener.openApplication(at: bundleURL, createsNewInstance: true)
        } catch {
            Log.lifecycle.error("relaunch failed: \(String(describing: error), privacy: .public)")
            throw error
        }
        Log.lifecycle.info("new instance opened; terminating")
        terminator.terminate()
    }
}
