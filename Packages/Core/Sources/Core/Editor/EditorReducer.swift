import CoreGraphics

/// Pure, synchronous reducer of an overlay session (plan §3.8, §4.4–§4.8).
///
/// The only non-determinism: new annotations and text boxes get fresh `UUID`s.
public enum EditorReducer {
    /// Largest width / font-size change per scroll event; v1 uses `round(deltaY)` clamped to ±1 (F14).
    public static let SCROLL_MAX_STEP: CGFloat = 1

    public static func reduce(_ state: EditorState, _ action: EditorAction) -> EditorTransition {
        switch action {
        case let .mouseDown(displayID, point, clickCount):
            return EditorTransition(mouseDown(state, on: displayID, at: point, clickCount: clickCount))
        case let .mouseDragged(point):
            return EditorTransition(mouseDragged(state, to: point))
        case let .mouseUp(point):
            return EditorTransition(mouseUp(state, at: point))
        case let .command(command):
            return reduceCommand(state, command)
        case let .export(kind):
            return export(state, kind)
        default:
            return EditorTransition(reduceToolbar(state, action))
        }
    }

    // MARK: - Toolbar and text actions

    private static func reduceToolbar(_ state: EditorState, _ action: EditorAction) -> EditorState {
        switch action {
        case let .selectTool(tool):
            return settingTool(state, tool == state.tool ? nil : tool)
        case let .setColor(color):
            return state.updating { $0.color = color; $0.textDraft = $0.textDraft?.withColor(color) }
        case let .scroll(deltaY, overTextBox):
            return scrolled(state, deltaY: deltaY, overTextBox: overTextBox)
        case let .adjustFontSize(delta):
            return adjustingFontSize(state, by: delta)
        case .undoButton:
            return undo(state)
        case let .textChanged(string):
            return state.updating { $0.textDraft = $0.textDraft?.withString(string) }
        case let .moveTextBox(delta):
            return state.updating { $0.textDraft = $0.textDraft?.moved(by: delta) }
        case .commitText:
            return committingText(state)
        case let .activateDisplay(displayID):
            guard state.screenBounds[displayID] != nil else { return state }
            return state.updating { $0.activeDisplayID = displayID }
        case .clear:
            return state.updating { $0.selection = nil; $0.pointer = nil }
        default:
            return state
        }
    }

    // MARK: - Keyboard (plan §4.5)

    private static func reduceCommand(_ state: EditorState, _ command: OverlayCommand) -> EditorTransition {
        switch command {
        case .escape:
            return escape(state)
        case .copy:
            return export(state, .copy)
        case .save:
            return export(state, .save)
        case .print:
            return export(state, .print)
        case .close:
            return EditorTransition(state, effect: .cancelSession)
        case .toggleFullscreen:
            return EditorTransition(toggledFullscreen(state))
        case .undo:
            return EditorTransition(undo(state))
        case .redo:
            return EditorTransition(state.updating { $0.history = $0.history.redone() ?? $0.history })
        case let .adjustWidth(delta):
            return EditorTransition(adjustingWidth(state, by: delta))
        case let .arrow(key, resize, isRepeat):
            let reset = settingTool(state, nil)
            guard let displayID = reset.selection?.displayID else { return EditorTransition(reset) }
            return EditorTransition(applyingSelection(
                reset, .arrow(key, resize: resize, isRepeat: isRepeat), on: displayID))
        case .unsupported:
            return EditorTransition(state, effect: .beep)
        }
    }

    /// Two-stage Esc (F10): open text or an active tool → commit text and deselect; else cancel.
    private static func escape(_ state: EditorState) -> EditorTransition {
        guard state.textDraft != nil || state.tool != nil else {
            return EditorTransition(state, effect: .cancelSession)
        }
        return EditorTransition(settingTool(state, nil))
    }

    /// Commits open text and deselects the tool, then exports; beeps without a non-empty selection (F17).
    private static func export(_ state: EditorState, _ kind: ExportKind) -> EditorTransition {
        guard let rect = state.selection?.selection?.rect, rect.width > 0, rect.height > 0 else {
            return EditorTransition(state, effect: .beep)
        }
        let prepared = settingTool(state, nil).updating { $0.pointer = nil }
        return EditorTransition(prepared, effect: .export(kind))
    }

    /// Full-screen toggle on the selection's screen, or on the active screen without a selection.
    private static func toggledFullscreen(_ state: EditorState) -> EditorState {
        guard let displayID = state.selection?.displayID ?? state.activeDisplayID else { return state }
        return applyingSelection(state, .toggleFullscreen, on: displayID)
    }

    // MARK: - Tool, undo, width

    /// The single path that changes the tool (NR-7): commits open text and drops a stroke in progress.
    static func settingTool(_ state: EditorState, _ tool: Tool?) -> EditorState {
        committingText(state).updating { next in
            next.tool = tool
            if case .selecting = next.pointer { return }
            next.pointer = nil
        }
    }

    /// With open text: discard the box only (History untouched). Otherwise step back; when nothing is
    /// left to undo the tool resets to none (report §4.6).
    private static func undo(_ state: EditorState) -> EditorState {
        guard state.textDraft == nil else {
            return state.updating { $0.textDraft = nil; $0.pointer = nil }
        }
        let undone = state.updating { $0.history = $0.history.undone() ?? $0.history }
        return undone.history.canUndo ? undone : settingTool(undone, nil)
    }

    private static func scrolled(_ state: EditorState, deltaY: CGFloat, overTextBox: Bool) -> EditorState {
        guard deltaY.isFinite else { return state }
        let step = deltaY.rounded().clamped(to: -SCROLL_MAX_STEP...SCROLL_MAX_STEP)
        guard step != 0 else { return state }
        let isFontTarget = overTextBox && state.textDraft != nil
        return isFontTarget ? adjustingFontSize(state, by: step) : adjustingWidth(state, by: step)
    }

    private static func adjustingWidth(_ state: EditorState, by delta: CGFloat) -> EditorState {
        guard delta.isFinite else { return state }
        return state.updating {
            $0.lineWidth = ($0.lineWidth + delta).clamped(to: CoreConstants.LINE_WIDTH_RANGE)
        }
    }

    /// Changes the open box's size (or the session size without a box); both end up equal.
    private static func adjustingFontSize(_ state: EditorState, by delta: CGFloat) -> EditorState {
        guard delta.isFinite else { return state }
        let base = state.textDraft?.fontSize ?? state.fontSize
        let size = (base + delta).clamped(to: CoreConstants.FONT_SIZE_RANGE)
        return state.updating { $0.fontSize = size; $0.textDraft = $0.textDraft?.withFontSize(size) }
    }

    // MARK: - Selection

    /// Runs `SelectionReducer` on the selection of `displayID` (a fresh one if the selection is on
    /// another screen, which clears it there). A state without a selection or gesture becomes nil (idle).
    static func applyingSelection(
        _ state: EditorState, _ event: SelectionEvent, on displayID: CGDirectDisplayID
    ) -> EditorState {
        guard let bounds = state.screenBounds[displayID] else { return state }
        let current = state.selection.flatMap { $0.displayID == displayID ? $0 : nil }
            ?? SelectionState(displayID: displayID)
        let next = SelectionReducer.reduce(current, event, bounds: bounds, scale: state.scale(for: displayID))
        let isIdle = next.selection == nil && next.gesture == nil
        return state.updating { $0.selection = isIdle ? nil : next }
    }
}
