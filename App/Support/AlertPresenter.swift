import AppKit

/// Presents an `AppError` as one modal `NSAlert` (plan §3.11) and logs it.
/// Callers present only after the overlays have closed.
final class AlertPresenter: AlertPresenting {
    func present(_ error: AppError) {
        Log.lifecycle.error("\(error.logDescription, privacy: .private)")
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = error.userMessage
        alert.informativeText = error.alertDetail ?? ""
        NSApp.activate()
        alert.runModal()
    }
}
