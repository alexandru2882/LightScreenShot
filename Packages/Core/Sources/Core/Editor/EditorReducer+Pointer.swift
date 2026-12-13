import CoreGraphics

/// Mouse handling (plan §4.4 routing table, §4.7 drafts, §4.8 text box).
extension EditorReducer {
    /// Mouse-down routing:
    /// - no tool: `SelectionReducer` (handle → resize, inside → move / even click count → full screen,
    ///   outside → new selection; a selection on another screen is cleared);
    /// - tools 0–5: start a draft anywhere, selection unchanged;
    /// - text: on the open box's margin drag it, elsewhere commit open text, then reopen the text
    ///   annotation under the point or open a new box there.
    /// The point is clamped to the screen; a display without bounds is ignored.
    static func mouseDown(
        _ state: EditorState, on displayID: CGDirectDisplayID, at point: CGPoint, clickCount: Int
    ) -> EditorState {
        guard let bounds = state.screenBounds[displayID] else { return state }
        let p = point.clamped(to: bounds)
        let active = state.updating { $0.activeDisplayID = displayID }
        switch active.tool {
        case nil:
            return applyingSelection(active, .mouseDown(p, clickCount: clickCount), on: displayID)
                .updating { $0.pointer = .selecting(displayID) }
        case .text:
            return textMouseDown(active, on: displayID, at: p)
        case let tool?:
            let stroke = DrawingStroke(tool: tool, displayID: displayID, points: [p])
            return active.updating { $0.pointer = .drawing(stroke) }
        }
    }

    static func mouseDragged(_ state: EditorState, to point: CGPoint) -> EditorState {
        switch state.pointer {
        case nil:
            return state
        case let .selecting(displayID):
            return applyingSelection(state, .mouseDragged(point), on: displayID)
        case let .drawing(stroke):
            return state.updating { $0.pointer = .drawing(extended(stroke, to: point, in: state)) }
        case let .movingText(last):
            return movingText(state, from: last, to: point)
        }
    }

    /// Ends the gesture; a draft is committed as one history step unless the discard rules apply.
    static func mouseUp(_ state: EditorState, at point: CGPoint) -> EditorState {
        switch state.pointer {
        case nil:
            return state
        case let .selecting(displayID):
            return applyingSelection(state, .mouseUp(point), on: displayID).updating { $0.pointer = nil }
        case let .drawing(stroke):
            let finished = state.updating { $0.pointer = .drawing(extended(stroke, to: point, in: state)) }
            return committingDraft(finished).updating { $0.pointer = nil }
        case let .movingText(last):
            return movingText(state, from: last, to: point).updating { $0.pointer = nil }
        }
    }

    // MARK: - Drawing

    private static func extended(_ stroke: DrawingStroke, to point: CGPoint, in state: EditorState) -> DrawingStroke {
        guard let bounds = state.screenBounds[stroke.displayID] else { return stroke }
        return stroke.appending(point.clamped(to: bounds))
    }

    private static func committingDraft(_ state: EditorState) -> EditorState {
        guard let draft = state.draft, draft.isCommittable else { return state }
        return state.updating { $0.history = $0.history.committing($0.document.appending(draft)) }
    }

    // MARK: - Text

    /// Hit-test slack for reopening text: the text bounds only.
    private static let textHitTolerance: CGFloat = 0

    private static func textMouseDown(
        _ state: EditorState, on displayID: CGDirectDisplayID, at p: CGPoint
    ) -> EditorState {
        if let box = state.textDraft, box.displayID == displayID, box.isOnDragMargin(p) {
            return state.updating { $0.pointer = .movingText(last: p) }
        }
        let committed = committingText(state)
        let box = reopenableText(at: p, on: displayID, in: committed.document).flatMap(TextDraft.init(reopening:))
            ?? TextDraft(displayID: displayID, topLeft: p, fontSize: committed.fontSize, color: committed.color)
        return committed.updating { $0.textDraft = box; $0.pointer = .movingText(last: p) }
    }

    private static func reopenableText(
        at p: CGPoint, on displayID: CGDirectDisplayID, in document: AnnotationDocument
    ) -> Annotation? {
        let texts = document.filtered(displayID: displayID).items.filter {
            if case .text = $0.kind { return true }
            return false
        }
        let candidates = AnnotationDocument(items: texts)
        guard let id = AnnotationHitTester.hit(p, in: candidates, tolerance: textHitTolerance) else { return nil }
        return texts.first { $0.id == id }
    }

    private static func movingText(_ state: EditorState, from last: CGPoint, to point: CGPoint) -> EditorState {
        guard let box = state.textDraft, let bounds = state.screenBounds[box.displayID] else { return state }
        let q = point.clamped(to: bounds)
        return state.updating {
            $0.textDraft = box.moved(by: q.offset(from: last))
            $0.pointer = .movingText(last: q)
        }
    }

    /// Closes the open box. Non-empty text is added (new box) or replaces the original (reopened box);
    /// empty or whitespace-only text is discarded, removing a reopened original. One history step,
    /// none when the document does not change.
    static func committingText(_ state: EditorState) -> EditorState {
        guard let box = state.textDraft else { return state }
        let document = state.document
        let annotation = box.annotation
        let next: AnnotationDocument
        switch (box.original, annotation.isCommittable) {
        case let (original?, true):
            next = document.replacing(original.id, with: annotation)
        case let (original?, false):
            next = AnnotationDocument(items: document.items.filter { $0.id != original.id })
        case (nil, true):
            next = document.appending(annotation)
        case (nil, false):
            next = document
        }
        return state.updating {
            $0.textDraft = nil
            if next != document { $0.history = $0.history.committing(next) }
        }
    }
}
