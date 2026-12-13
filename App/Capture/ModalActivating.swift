import AppKit

/// Focus handling around the Save, Print and Share modals (plan §4.3, D4): record the frontmost app,
/// activate this one for the panel, and give focus back when the panel ends.
protocol ModalActivating: AnyObject {
    func activateForModal()
    func restorePreviousApp()
}

final class LiveModalActivation: ModalActivating {
    private var previous: NSRunningApplication?

    func activateForModal() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        previous = frontmost == NSRunningApplication.current ? nil : frontmost
        NSApp.activate()
    }

    func restorePreviousApp() {
        previous?.activate()
        previous = nil
    }
}
