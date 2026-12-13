import Core
import CoreGraphics

/// Builds the Core `ExportRequest` from a finished editor state (plan §4.9.2, SEAMS.md).
enum ExportRequestBuilder {
    /// The selection's capture, its snapped rect and only that display's annotations; nil without a
    /// non-empty selection or without a capture for its display.
    static func request(from state: EditorState, outputScale: OutputScale) -> ExportRequest? {
        guard let owner = state.selection, let rect = owner.selection?.rect,
              rect.width > 0, rect.height > 0,
              let capture = state.captures[owner.displayID] else { return nil }
        return ExportRequest(
            capture: capture, selection: rect,
            annotations: state.document.filtered(displayID: owner.displayID),
            outputScale: outputScale)
    }

    /// The selection in global Cocoa screen coordinates (share anchor fallback).
    static func globalSelectionRect(of request: ExportRequest) -> CGRect {
        let origin = request.capture.screen.frame.origin
        return request.selection.offsetBy(dx: origin.x, dy: origin.y)
    }
}
