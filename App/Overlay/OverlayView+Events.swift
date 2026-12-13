import AppKit
import Core

/// Mouse, keyboard, scroll and cursor handling of `OverlayView` (plan §4.3–§4.5).
extension OverlayView {
    override var acceptsFirstResponder: Bool { true }
    override var isFlipped: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: Tracking (cursor updates while another app is frontmost, plan §4.3)

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.cursorUpdate, .mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        pointerEntered()
    }

    override func mouseExited(with event: NSEvent) {
        pointer = nil
        refreshChrome()
    }

    /// Becomes key and the active display unless the colour panel is visible (E5) or a text box is
    /// open on another display (its window keeps the keyboard).
    func pointerEntered() {
        guard !isColorPanelVisible(), !isTextBoxOpenElsewhere else { return }
        requestKey(window)
        onAction(.activateDisplay(displayID))
    }

    private var isTextBoxOpenElsewhere: Bool {
        guard let draft = state?.textDraft else { return false }
        return draft.displayID != displayID
    }

    override func cursorUpdate(with event: NSEvent) {
        updateCursor(at: location(of: event))
    }

    override func mouseMoved(with event: NSEvent) {
        let point = location(of: event)
        pointer = point
        refreshChrome()
        updateCursor(at: point)
    }

    // MARK: Mouse

    override func mouseDown(with event: NSEvent) {
        if !isTextBoxOpen { window?.makeFirstResponder(self) }
        let point = location(of: event)
        pointer = point
        onAction(.mouseDown(displayID: displayID, point: point, clickCount: event.clickCount))
        updateCursor(at: point)
    }

    override func mouseDragged(with event: NSEvent) {
        let point = location(of: event)
        pointer = point
        onAction(.mouseDragged(point))
        updateCursor(at: point)
    }

    override func mouseUp(with event: NSEvent) {
        let point = location(of: event)
        onAction(.mouseUp(point))
        updateCursor(at: point)
    }

    override func scrollWheel(with event: NSEvent) {
        let point = location(of: event)
        onAction(OverlayInputHandler.scroll(deltaY: event.scrollingDeltaY, overTextBox: isOverTextBox(point)))
    }

    // MARK: Keyboard

    override func keyDown(with event: NSEvent) {
        _ = handleKeyDown(KeyInput(event: event))
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown else { return super.performKeyEquivalent(with: event) }
        return handle(OverlayInputHandler.keyEquivalent(KeyInput(event: event), isTextBoxOpen: isTextBoxOpen))
            || super.performKeyEquivalent(with: event)
    }

    /// Keys reaching the overlay view itself; true when handled.
    @discardableResult
    func handleKeyDown(_ input: KeyInput) -> Bool {
        handle(OverlayInputHandler.keyDown(input, isTextBoxOpen: isTextBoxOpen))
    }

    private func handle(_ handling: KeyHandling) -> Bool {
        switch handling {
        case .pass:
            return false
        case .editText(let command):
            onEditText(command)
        case .send(let actions):
            actions.forEach { onAction($0) }
        }
        return true
    }

    // MARK: Helpers

    private func location(of event: NSEvent) -> CGPoint {
        convert(event.locationInWindow, from: nil)
    }

    private func isOverTextBox(_ point: CGPoint) -> Bool {
        guard let draft = state?.textDraft, draft.displayID == displayID else { return false }
        return draft.isOnDragMargin(point)
    }

    /// Cursor from Core's `CursorResolver` for this screen's selection and gesture.
    func updateCursor(at point: CGPoint) {
        guard let state else { return }
        let owner = selectionState(in: state)
        let isDraggingText: Bool
        if case .movingText = state.pointer { isDraggingText = true } else { isDraggingText = false }
        let kind = CursorResolver.cursor(
            at: point, selection: owner?.selection, gesture: owner?.gesture, tool: state.tool,
            isOverTextBox: isOverTextBox(point), isDraggingTextBox: isDraggingText)
        onCursor(kind)
    }
}
