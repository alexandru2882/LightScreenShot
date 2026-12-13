import AppKit
import Core

/// The shared `NSColorPanel` raised above the overlay, in crayon mode (plan §4.6, D7, G18).
/// Its level and deactivation behaviour are restored on `close()`.
final class ColorPanelBridge: NSObject {
    /// One above the overlay panels.
    static let LEVEL = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)

    private struct SavedState {
        let level: NSWindow.Level
        let hidesOnDeactivate: Bool
    }

    /// Resolved lazily: creating the shared panel is slow and most sessions never open it.
    private let panelProvider: () -> NSColorPanel
    private var saved: SavedState?
    private var onChange: ((RGBAColor) -> Void)?

    init(panel: @autoclosure @escaping () -> NSColorPanel = NSColorPanel.shared) {
        panelProvider = panel
    }

    var isVisible: Bool { saved != nil && panelProvider().isVisible }

    func show(color: RGBAColor, onChange: @escaping (RGBAColor) -> Void) {
        let panel = panelProvider()
        if saved == nil {
            saved = SavedState(level: panel.level, hidesOnDeactivate: panel.hidesOnDeactivate)
        }
        panel.hidesOnDeactivate = false
        panel.level = Self.LEVEL
        panel.mode = .crayon
        panel.showsAlpha = false
        panel.isContinuous = true
        panel.setTarget(nil)
        panel.color = NSColor(color)
        self.onChange = onChange
        panel.setTarget(self)
        panel.setAction(#selector(colorChanged(_:)))
        panel.orderFrontRegardless()
    }

    func close() {
        guard let saved else { return }
        let panel = panelProvider()
        panel.setTarget(nil)
        panel.setAction(nil)
        panel.orderOut(nil)
        panel.level = saved.level
        panel.hidesOnDeactivate = saved.hidesOnDeactivate
        self.saved = nil
        onChange = nil
    }

    @objc func colorChanged(_ sender: NSColorPanel) {
        guard let color = RGBAColor(sender.color) else { return }
        onChange?(color)
    }
}
