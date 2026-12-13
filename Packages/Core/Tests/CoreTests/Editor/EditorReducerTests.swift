import CoreGraphics
import Testing
@testable import Core

/// Where the mouse goes down relative to the fixture selection.
enum RoutingZone: String, Sendable, CaseIterable {
    case handle, inside, insideDoubleClick, outside

    var point: CGPoint {
        switch self {
        case .handle: EditorFixture.handlePoint
        case .inside, .insideDoubleClick: EditorFixture.insidePoint
        case .outside: EditorFixture.outsidePoint
        }
    }

    var clickCount: Int { self == .insideDoubleClick ? 2 : 1 }
}

/// What the mouse-down must produce (plan §4.4 routing table).
enum RoutingOutcome: Sendable, Equatable {
    case resizing, moving, toggledFullscreen, creating, draft, textBox
}

struct RoutingRow: Sendable, CustomStringConvertible {
    let tool: Tool?
    let zone: RoutingZone
    let outcome: RoutingOutcome

    var description: String { "\(tool.map { "\($0)" } ?? "none") × \(zone.rawValue) → \(outcome)" }

    static let all: [RoutingRow] = selectionRows + drawingRows + textRows

    static let selectionRows = [
        RoutingRow(tool: nil, zone: .handle, outcome: .resizing),
        RoutingRow(tool: nil, zone: .inside, outcome: .moving),
        RoutingRow(tool: nil, zone: .insideDoubleClick, outcome: .toggledFullscreen),
        RoutingRow(tool: nil, zone: .outside, outcome: .creating),
    ]

    static let drawingRows = Tool.allCases.filter { $0 != .text }.flatMap { tool in
        RoutingZone.allCases.map { RoutingRow(tool: tool, zone: $0, outcome: .draft) }
    }

    static let textRows = RoutingZone.allCases.map { RoutingRow(tool: .text, zone: $0, outcome: .textBox) }
}

@Suite struct EditorReducerTests {
    typealias F = EditorFixture

    // MARK: - Mouse-down routing (plan §4.4)

    @Test(arguments: RoutingRow.all)
    func mouseDownRoutingTable(_ row: RoutingRow) throws {
        let start = F.state(tool: row.tool)
        let down = F.run(start, .mouseDown(displayID: F.mainID, point: row.zone.point, clickCount: row.zone.clickCount))
        #expect(down.isMouseDown)
        let selection = try #require(down.selection)
        switch row.outcome {
        case .resizing:
            #expect(selection.gesture == .resizing(.bottomLeft, original: F.selectionRect))
        case .moving:
            #expect(selection.gesture == .moving(start: F.insidePoint, original: F.selectionRect))
        case .toggledFullscreen:
            #expect(selection.selection?.rect == F.bounds)
            #expect(selection.preFullscreen == F.selectionRect)
        case .creating:
            #expect(selection.gesture == .creating(anchor: F.outsidePoint))
        case .draft:
            #expect(selection == start.selection)
            #expect(down.draft?.displayID == F.mainID)
            #expect(down.textDraft == nil)
        case .textBox:
            #expect(selection == start.selection)
            #expect(down.textDraft?.topLeft == row.zone.point)
            #expect(down.draft == nil)
        }
    }

    @Test func mouseDownOnUnknownDisplayIsIgnored() {
        let start = F.state()
        let next = F.run(start, .mouseDown(displayID: 99, point: .zero, clickCount: 1))
        #expect(next == start)
    }

    @Test func mouseEventsWithoutGestureAreIgnored() {
        let start = F.state()
        #expect(F.run(start, .mouseDragged(.zero), .mouseUp(.zero)) == start)
    }

    @Test func drawingIsClampedToTheScreen() throws {
        let s = F.run(
            F.state(tool: .rectangle),
            .mouseDown(displayID: F.mainID, point: CGPoint(x: -50, y: 10), clickCount: 1),
            .mouseDragged(CGPoint(x: 900, y: 700)))
        let draft = try #require(s.draft)
        guard case .rectangle(let box) = draft.kind else { Issue.record("expected rectangle"); return }
        #expect(box.rect == CGRect(x: 0, y: 10, width: 800, height: 590))
    }

    @Test func drawingOnAnotherScreenKeepsTheSelection() {
        let start = F.state(tool: .line)
        let s = F.stroke(start, from: CGPoint(x: 10, y: 10), to: CGPoint(x: 90, y: 90), on: F.otherID)
        #expect(s.selection == start.selection)
        #expect(s.document.items.map(\.displayID) == [F.otherID])
    }

    // MARK: - Tools

    @Test func selectingActiveToolAgainDeselects() {
        let s = F.run(F.state(), .selectTool(.arrow))
        #expect(s.tool == .arrow)
        #expect(F.run(s, .selectTool(.arrow)).tool == nil)
        #expect(F.run(s, .selectTool(.pencil)).tool == .pencil)
    }

    @Test func toolChangeDropsStrokeInProgress() {
        let s = F.run(
            F.state(tool: .pencil),
            .mouseDown(displayID: F.mainID, point: CGPoint(x: 10, y: 10), clickCount: 1),
            .selectTool(.line))
        #expect(s.draft == nil)
        #expect(!s.isMouseDown)
    }

    // MARK: - Drafts (plan §4.7)

    @Test(arguments: Tool.allCases.filter { $0 != .text })
    func dragCommitsOneAnnotationPerStroke(_ tool: Tool) {
        let s = F.stroke(F.state(tool: tool), from: CGPoint(x: 10, y: 10), to: CGPoint(x: 60, y: 40))
        #expect(s.document.items.count == 1)
        #expect(s.history.past.count == 1)
        #expect(s.draft == nil)
        #expect(!s.isMouseDown)
    }

    @Test func draftUsesCurrentStyle() throws {
        let blue = RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)
        let s = F.run(
            F.state(tool: .line), .setColor(blue), .command(.adjustWidth(by: 4)),
            .mouseDown(displayID: F.mainID, point: CGPoint(x: 10, y: 10), clickCount: 1),
            .mouseDragged(CGPoint(x: 50, y: 10)))
        let draft = try #require(s.draft)
        #expect(draft.kind == .line(SegmentShape(
            start: CGPoint(x: 10, y: 10), end: CGPoint(x: 50, y: 10), style: StrokeStyle(color: blue, width: 7))))
    }

    @Test func markerDraftUsesAlpha03() throws {
        let s = F.run(
            F.state(tool: .marker),
            .mouseDown(displayID: F.mainID, point: CGPoint(x: 10, y: 10), clickCount: 1),
            .mouseDragged(CGPoint(x: 50, y: 10)))
        guard case .marker(let shape) = try #require(s.draft).kind else { Issue.record("expected marker"); return }
        #expect(shape.style.color.alpha == CoreConstants.MARKER_ALPHA)
        #expect(shape.points.count == 2)
    }

    @Test func pencilClickWithoutMovementIsDiscarded() {
        let p = CGPoint(x: 10, y: 10)
        let s = F.run(F.state(tool: .pencil), .mouseDown(displayID: F.mainID, point: p, clickCount: 1), .mouseDragged(p), .mouseUp(p))
        #expect(s.document.items.isEmpty)
        #expect(!s.history.canUndo)
    }

    @Test func tinyShapeIsDiscarded() {
        let s = F.stroke(F.state(tool: .ellipse), from: CGPoint(x: 10, y: 10), to: CGPoint(x: 10.5, y: 10.5))
        #expect(s.document.items.isEmpty)
        #expect(!s.history.canUndo)
    }

    @Test func annotationsOnIncludesLiveDraftForThatScreenOnly() {
        let s = F.run(
            F.stroke(F.state(tool: .line), from: CGPoint(x: 10, y: 10), to: CGPoint(x: 90, y: 10)),
            .mouseDown(displayID: F.mainID, point: CGPoint(x: 10, y: 50), clickCount: 1),
            .mouseDragged(CGPoint(x: 90, y: 50)))
        #expect(s.annotations(on: F.mainID).count == 2)
        #expect(s.annotations(on: F.otherID).isEmpty)
    }

    // MARK: - Undo / redo

    @Test func undoToEmptyResetsTool() {
        let drawn = F.stroke(
            F.stroke(F.state(tool: .line), from: CGPoint(x: 10, y: 10), to: CGPoint(x: 90, y: 10)),
            from: CGPoint(x: 10, y: 50), to: CGPoint(x: 90, y: 50))
        let once = F.run(drawn, .command(.undo))
        #expect(once.document.items.count == 1)
        #expect(once.tool == .line)
        let twice = F.run(once, .undoButton)
        #expect(twice.document.items.isEmpty)
        #expect(twice.tool == nil)
    }

    @Test func undoOnEmptyHistoryResetsTool() {
        let s = F.run(F.state(tool: .arrow), .command(.undo))
        #expect(s.tool == nil)
        #expect(s.history == F.state().history)
    }

    @Test func undoButtonWithOpenTextDiscardsBoxOnly() {
        let drawn = F.stroke(F.state(tool: .line), from: CGPoint(x: 10, y: 10), to: CGPoint(x: 90, y: 10))
        let typing = F.typed("hello", in: F.run(drawn, .selectTool(.text)))
        let s = F.run(typing, .undoButton)
        #expect(s.textDraft == nil)
        #expect(s.history == drawn.history)
        #expect(s.tool == .text)
        let next = F.run(s, .undoButton)
        #expect(next.document.items.isEmpty)
    }

    @Test func redoReappliesUndoneStroke() {
        let drawn = F.stroke(F.state(tool: .line), from: CGPoint(x: 10, y: 10), to: CGPoint(x: 90, y: 10))
        let undone = F.run(drawn, .command(.undo))
        let redone = F.run(undone, .command(.redo))
        #expect(redone.document == drawn.document)
        #expect(!redone.history.canRedo)
    }

    @Test func redoWithNothingToRedoIsNoOp() {
        let start = F.state()
        #expect(F.run(start, .command(.redo)) == start)
    }

    // MARK: - Escape (two-stage, F10)

    @Test func escapeWithToolDeselectsTool() {
        let transition = EditorReducer.reduce(F.state(tool: .pencil), .command(.escape))
        #expect(transition.state.tool == nil)
        #expect(transition.effect == nil)
    }

    @Test func escapeWithoutToolCancelsSession() {
        let transition = EditorReducer.reduce(F.state(), .command(.escape))
        #expect(transition.effect == .cancelSession)
    }

    @Test func escapeTwiceFromToolCancels() {
        let first = EditorReducer.reduce(F.state(tool: .text), .command(.escape))
        #expect(first.effect == nil)
        #expect(EditorReducer.reduce(first.state, .command(.escape)).effect == .cancelSession)
    }

    @Test func closeCancelsAndUnsupportedBeeps() {
        #expect(EditorReducer.reduce(F.state(), .command(.close)).effect == .cancelSession)
        let beep = EditorReducer.reduce(F.state(), .command(.unsupported))
        #expect(beep.effect == .beep)
        #expect(beep.state == F.state())
    }

    // MARK: - Export

    @Test(arguments: [
        (OverlayCommand.copy, ExportKind.copy), (.save, .save), (.print, .print),
    ])
    func exportCommandsEmitExportEffect(_ command: OverlayCommand, _ kind: ExportKind) {
        let transition = EditorReducer.reduce(F.state(tool: .pencil), .command(command))
        #expect(transition.effect == .export(kind))
        #expect(transition.state.tool == nil)
    }

    @Test func shareButtonExports() {
        #expect(EditorReducer.reduce(F.state(), .export(.share)).effect == .export(.share))
    }

    @Test(arguments: ExportKind.allCases)
    func exportWithoutSelectionBeeps(_ kind: ExportKind) {
        let start = F.state(tool: .pencil, selection: nil)
        let transition = EditorReducer.reduce(start, .export(kind))
        #expect(transition.effect == .beep)
        #expect(transition.state == start)
    }

    // MARK: - Keyboard selection commands

    @Test func arrowsResetToolThenMoveSelection() throws {
        let s = F.run(F.state(tool: .rectangle), .command(.arrow(.right, resize: false, isRepeat: false)))
        #expect(s.tool == nil)
        #expect(try #require(s.selection?.selection).rect == F.selectionRect.offsetBy(dx: 1, dy: 0))
    }

    @Test func shiftArrowRepeatResizesBy2() throws {
        let s = F.run(F.state(), .command(.arrow(.right, resize: true, isRepeat: true)))
        #expect(try #require(s.selection?.selection).rect.width == F.selectionRect.width + 2)
    }

    @Test func arrowWithoutSelectionOnlyResetsTool() {
        let s = F.run(F.state(tool: .line, selection: nil), .command(.arrow(.up, resize: false, isRepeat: false)))
        #expect(s.tool == nil)
        #expect(s.selection == nil)
    }

    @Test func toggleFullscreenTwiceRestores() throws {
        let full = F.run(F.state(), .command(.toggleFullscreen))
        #expect(try #require(full.selection?.selection).rect == F.bounds)
        let restored = F.run(full, .command(.toggleFullscreen))
        #expect(try #require(restored.selection?.selection).rect == F.selectionRect)
    }

    @Test func toggleFullscreenWithoutSelectionUsesActiveDisplay() throws {
        let start = F.state(selection: nil)
        #expect(F.run(start, .command(.toggleFullscreen)) == start)
        let s = F.run(start, .activateDisplay(F.otherID), .command(.toggleFullscreen))
        #expect(s.selection?.displayID == F.otherID)
        #expect(try #require(s.selection?.selection).rect == F.bounds)
    }

    @Test func activatingUnknownDisplayIsIgnored() {
        let start = F.state()
        #expect(F.run(start, .activateDisplay(42)) == start)
    }

    @Test func clearDropsSelectionAndGesture() {
        let s = F.run(
            F.state(), .mouseDown(displayID: F.mainID, point: F.insidePoint, clickCount: 1), .clear)
        #expect(s.selection == nil)
        #expect(!s.isMouseDown)
    }
}
