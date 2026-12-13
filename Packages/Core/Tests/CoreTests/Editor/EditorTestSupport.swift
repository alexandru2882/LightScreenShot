import CoreGraphics
import Foundation
@testable import Core

/// Shared fixtures for the editor tests: two 800×600 pt screens, no captures (scale 1).
enum EditorFixture {
    static let mainID: CGDirectDisplayID = 1
    static let otherID: CGDirectDisplayID = 2
    static let bounds = CGRect(x: 0, y: 0, width: 800, height: 600)
    static let selectionRect = CGRect(x: 100, y: 100, width: 200, height: 150)

    static let handlePoint = CGPoint(x: 100, y: 100)
    static let insidePoint = CGPoint(x: 200, y: 175)
    static let outsidePoint = CGPoint(x: 500, y: 500)

    static func initial() -> EditorState {
        EditorState.initial(
            captures: [:], screens: [mainID: bounds, otherID: bounds], color: .defaultRed)
    }

    /// Initial state with `selection` drawn on the main screen (by mouse), then `tool` selected.
    static func state(tool: Tool? = nil, selection: CGRect? = selectionRect) -> EditorState {
        let selected = selection.map { select($0, in: initial()) } ?? initial()
        return tool.map { run(selected, .selectTool($0)) } ?? selected
    }

    static func select(_ rect: CGRect, on displayID: CGDirectDisplayID = mainID, in state: EditorState) -> EditorState {
        run(
            state,
            .mouseDown(displayID: displayID, point: rect.origin, clickCount: 1),
            .mouseDragged(CGPoint(x: rect.maxX, y: rect.maxY)),
            .mouseUp(CGPoint(x: rect.maxX, y: rect.maxY)))
    }

    static func run(_ state: EditorState, _ actions: EditorAction...) -> EditorState {
        run(state, actions)
    }

    static func run(_ state: EditorState, _ actions: [EditorAction]) -> EditorState {
        actions.reduce(state) { EditorReducer.reduce($0, $1).state }
    }

    /// Drags with the active tool from `from` through `to` and releases.
    static func stroke(
        _ state: EditorState, from: CGPoint, to: CGPoint, on displayID: CGDirectDisplayID = mainID
    ) -> EditorState {
        run(
            state,
            .mouseDown(displayID: displayID, point: from, clickCount: 1),
            .mouseDragged(CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)),
            .mouseDragged(to),
            .mouseUp(to))
    }

    /// Opens a text box at `point` with the text tool and types `text`.
    static func typed(_ text: String, at point: CGPoint = CGPoint(x: 400, y: 400), in state: EditorState) -> EditorState {
        run(
            state,
            .mouseDown(displayID: mainID, point: point, clickCount: 1),
            .mouseUp(point),
            .textChanged(text))
    }

    static func textItems(_ state: EditorState) -> [TextShape] {
        state.document.items.compactMap {
            if case .text(let shape) = $0.kind { return shape }
            return nil
        }
    }

    /// A tiny opaque image `width` px wide for capture-based tests.
    static func image(width: Int, height: Int) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        return context.makeImage()
    }
}
