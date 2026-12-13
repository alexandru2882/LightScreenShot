import AppKit
import Core

/// The overlay UI of one session (plan §4.3): one `OverlayPanel` + `OverlayView` per captured display,
/// the toolbars, the text box, the colour panel and the cursor. Renders `EditorState`s and forwards
/// input to the coordinator; owns no editing logic.
final class OverlayController: OverlayPresenting {
    private(set) var panels: [OverlayPanel] = []
    private var views: [CGDirectDisplayID: OverlayView] = [:]
    private(set) var textBox: TextBoxView?
    private(set) var toolbars: ToolbarController
    private let cursor: CursorController
    private let colorPanel: ColorPanelBridge
    private let requestKey: (NSWindow) -> Void
    private var options = OverlayOptions(saveAt1x: false, showShareButton: false)
    private var onAction: (EditorAction) -> Void = { _ in }
    private var state: EditorState?

    init(
        cursor: CursorController = CursorController(),
        colorPanel: ColorPanelBridge = ColorPanelBridge(),
        requestKey: @escaping (NSWindow) -> Void = { $0.makeKey() }
    ) {
        self.cursor = cursor
        self.colorPanel = colorPanel
        self.requestKey = requestKey
        toolbars = ToolbarController(showsShare: false, onAction: { _ in }, onColorRequest: {})
    }

    func view(for displayID: CGDirectDisplayID) -> OverlayView? { views[displayID] }

    // MARK: - OverlayPresenting

    func show(_ state: EditorState, options: OverlayOptions, onAction: @escaping (EditorAction) -> Void) {
        self.options = options
        self.onAction = onAction
        toolbars = ToolbarController(
            showsShare: options.showsShareButton,
            onAction: { [weak self] in self?.onAction($0) },
            onColorRequest: { [weak self] in self?.showColorPanel() })
        state.captures.values.sorted { $0.screen.displayID < $1.screen.displayID }.forEach(makeOverlay)
        panels.forEach { $0.orderFrontRegardless() }
        update(state)
        focusPanelUnderMouse()
    }

    func update(_ state: EditorState) {
        self.state = state
        views.values.forEach { $0.render(state, options: options) }
        let toolbarState = ToolbarState(state)
        toolbars.update(toolbarState, host: toolbarState.displayID.flatMap { views[$0] })
        syncTextBox(state)
        cursor.setHidden(Self.isDrawing(state))
    }

    func close() {
        removeTextBox()
        toolbars.teardown()
        colorPanel.close()
        panels.forEach { $0.orderOut(nil); $0.close() }
        panels = []
        views = [:]
        state = nil
        cursor.restore()
    }

    var shareAnchor: CGRect? { toolbars.shareAnchor }

    // MARK: - Panels

    private func makeOverlay(_ capture: CapturedDisplay) {
        let panel = OverlayPanel(frame: capture.screen.frame)
        let view = OverlayView(capture: capture)
        view.onAction = { [weak self] in self?.onAction($0) }
        view.isColorPanelVisible = { [colorPanel] in colorPanel.isVisible }
        view.requestKey = { [requestKey] window in window.map(requestKey) }
        view.onCursor = { [cursor] in cursor.show($0) }
        view.onEditText = { [weak self] in self?.textBox?.perform($0) }
        panel.contentView = view
        panels.append(panel)
        views[capture.screen.displayID] = view
    }

    /// The panel under the mouse becomes key (report §3.3), else the first one.
    private func focusPanelUnderMouse() {
        let mouse = NSEvent.mouseLocation
        guard let panel = panels.first(where: { $0.frame.contains(mouse) }) ?? panels.first,
              let view = panel.contentView as? OverlayView else { return }
        requestKey(panel)
        panel.makeFirstResponder(view)
        onAction(.activateDisplay(view.displayID))
    }

    private static func isDrawing(_ state: EditorState) -> Bool {
        if case .drawing = state.pointer { return true }
        return false
    }

    // MARK: - Text box (plan §4.8)

    private func syncTextBox(_ state: EditorState) {
        guard let draft = state.textDraft, let host = views[draft.displayID] else {
            removeTextBox()
            return
        }
        if let textBox, textBox.draftID == draft.id, textBox.superview === host {
            textBox.apply(draft)
            return
        }
        removeTextBox()
        let box = TextBoxView(draft: draft) { [weak self] in self?.onAction($0) }
        if toolbars.action.superview === host {
            host.addSubview(box, positioned: .below, relativeTo: toolbars.action)   // toolbars stay on top
        } else {
            host.addSubview(box)
        }
        textBox = box
        host.window?.makeFirstResponder(box.textView)
    }

    private func removeTextBox() {
        guard let textBox else { return }
        if let window = textBox.window, window.firstResponder === textBox.textView {
            window.makeFirstResponder(window.contentView)
        }
        textBox.removeFromSuperview()
        self.textBox = nil
    }

    // MARK: - Colour panel (G18)

    private func showColorPanel() {
        guard let state else { return }
        colorPanel.show(color: state.color) { [weak self] in self?.onAction(.setColor($0)) }
    }
}
