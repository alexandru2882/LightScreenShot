import AppKit

/// `NSSharingServicePicker` anchored on a 1×1 transparent panel where the Share button was,
/// because the overlay has already closed (plan §4.9.8). Sharing services run outside the app.
final class SystemSharePicker: NSObject, SharePickerPresenting, NSSharingServicePickerDelegate {
    private struct Pending {
        let picker: NSSharingServicePicker
        let panel: ShareAnchorPanel
        let continuation: CheckedContinuation<Bool, Never>
    }

    private var pending: Pending?

    func share(_ fileURL: URL, anchor: CGRect) async -> Bool {
        guard pending == nil else {
            Log.export.error("share requested while the picker is open; ignored")
            return false
        }
        let panel = ShareAnchorPanel(anchor: anchor)
        panel.orderFrontRegardless()
        NSApp.activate()
        let picker = NSSharingServicePicker(items: [fileURL])
        picker.delegate = self
        return await withCheckedContinuation { continuation in
            pending = Pending(picker: picker, panel: panel, continuation: continuation)
            picker.show(relativeTo: .zero, of: panel.anchorView, preferredEdge: .minY)
        }
    }

    /// Called with the chosen service, or nil when the picker is dismissed.
    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        guard let current = pending else { return }
        pending = nil
        current.panel.close()
        Log.export.info("share \(service == nil ? "dismissed" : "service chosen", privacy: .public)")
        current.continuation.resume(returning: service != nil)
    }
}

/// Invisible floating panel at the Share button's screen position (global Cocoa coordinates).
final class ShareAnchorPanel: NSPanel {
    static let SIZE = CGSize(width: 1, height: 1)

    let anchorView = NSView(frame: NSRect(origin: .zero, size: SIZE))

    init(anchor: CGRect) {
        super.init(contentRect: Self.frame(for: anchor), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        contentView = anchorView
    }

    /// A 1×1 frame at the bottom centre of the button, so the picker opens just below it.
    static func frame(for anchor: CGRect) -> CGRect {
        CGRect(origin: CGPoint(x: anchor.midX, y: anchor.minY), size: SIZE)
    }
}
