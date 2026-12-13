import AppKit

// Small Shell ports over AppKit singletons, so the shell logic is testable with fakes.

/// Ends the process (Quit, A7).
protocol AppTerminating: AnyObject {
    func terminate()
}

/// Brings the accessory app forward for its windows without changing the activation policy (D3).
protocol AppActivating: AnyObject {
    func activate()
}

/// Runs work on a later main run-loop turn (menu-triggered capture, B3).
protocol Deferring: AnyObject {
    func perform(_ work: @escaping @MainActor () -> Void)
}

/// Shows a simple modal message (errors without an `AppError` case, e.g. a failed relaunch).
protocol MessageAlerting: AnyObject {
    func showMessage(_ message: String, detail: String?)
}

final class NSAppTerminator: AppTerminating {
    func terminate() { NSApp.terminate(nil) }
}

final class NSAppActivator: AppActivating {
    func activate() { NSApp.activate() }
}

final class MainQueueDeferrer: Deferring {
    func perform(_ work: @escaping @MainActor () -> Void) {
        DispatchQueue.main.async { work() }
    }
}

final class AlertMessagePresenter: MessageAlerting {
    func showMessage(_ message: String, detail: String?) {
        Log.lifecycle.error("\(message, privacy: .public)")
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = detail ?? ""
        NSApp.activate()
        alert.runModal()
    }
}
