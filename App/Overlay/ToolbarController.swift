import AppKit
import Core

/// Places the action and tools bars on the screen owning the selection with Core's `ToolbarLayout`,
/// hides them while the mouse is down and without a selection (plan §4.6, report §4.2).
final class ToolbarController {
    let action: ActionToolbarView
    let tools: ToolsToolbarView

    init(showsShare: Bool, onAction: @escaping (EditorAction) -> Void, onColorRequest: @escaping () -> Void) {
        action = ActionToolbarView(showsShare: showsShare, onAction: onAction)
        tools = ToolsToolbarView(onAction: onAction, onColorRequest: onColorRequest)
        action.isHidden = true
        tools.isHidden = true
    }

    /// Applies the derived toolbar state; `host` is the overlay view of `toolbar.displayID`.
    func update(_ toolbar: ToolbarState, host: NSView?) {
        tools.apply(toolbar)
        guard let host, let frames = toolbar.frames(
            actionSize: action.size, toolsBaseSize: ToolsToolbarView.BASE_SIZE,
            textSizeControlHeight: ToolsToolbarView.TEXT_SIZE_CONTROL_HEIGHT
        ) else {
            action.isHidden = true
            tools.isHidden = true
            return
        }
        attach(to: host)
        action.frame = frames.action
        tools.frame = frames.tools
        action.isHidden = false
        tools.isHidden = false
    }

    /// The Share button in global Cocoa screen coordinates (`ExportAction.share` anchor).
    var shareAnchor: CGRect? {
        guard let button = action.button(.share), let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    func teardown() {
        action.removeFromSuperview()
        tools.removeFromSuperview()
    }

    private func attach(to host: NSView) {
        for bar in [action, tools] as [NSView] where bar.superview !== host {
            bar.removeFromSuperview()
            host.addSubview(bar)
        }
    }
}
