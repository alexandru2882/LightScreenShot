import CoreGraphics
import Testing
@testable import Core

@Suite struct TextToolTests {
    typealias F = EditorFixture

    static func textState() -> EditorState { F.state(tool: .text) }

    @Test func default24pt() throws {
        let s = F.typed("a", in: Self.textState())
        #expect(s.fontSize == 24)
        #expect(try #require(s.textDraft).fontSize == 24)
        #expect(EditorState.initial(captures: [:], screens: [:], color: .defaultRed).fontSize == CoreConstants.DEFAULT_FONT_SIZE)
    }

    @Test func fontSizeClamped10to250() {
        let up = F.run(Self.textState(), .adjustFontSize(by: 1000))
        #expect(up.fontSize == 250)
        let down = F.run(Self.textState(), .adjustFontSize(by: -1000))
        #expect(down.fontSize == 10)
        #expect(F.run(Self.textState(), .adjustFontSize(by: .nan)).fontSize == 24)
    }

    @Test func fontSizeChangeAppliesToOpenBox() throws {
        let s = F.run(F.typed("a", in: Self.textState()), .adjustFontSize(by: 6), .scroll(deltaY: 3, overTextBox: true))
        #expect(try #require(s.textDraft).fontSize == 31)
        #expect(s.lineWidth == CoreConstants.DEFAULT_LINE_WIDTH)
    }

    @Test func colorChangeAppliesToOpenBox() throws {
        let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)
        let s = F.run(F.typed("a", in: Self.textState()), .setColor(green))
        #expect(try #require(s.textDraft).color == green)
        #expect(s.color == green)
    }

    @Test func escCommitsNonEmptyText() {
        let transition = EditorReducer.reduce(F.typed("hello", in: Self.textState()), .command(.escape))
        #expect(transition.effect == nil)
        #expect(transition.state.tool == nil)
        #expect(transition.state.textDraft == nil)
        #expect(F.textItems(transition.state).map(\.string) == ["hello"])
        #expect(transition.state.history.past.count == 1)
    }

    @Test(arguments: ["", "   ", "\n\t "])
    func escWithEmptyTextDiscards(_ text: String) {
        let s = F.run(F.typed(text, in: Self.textState()), .command(.escape))
        #expect(s.document.items.isEmpty)
        #expect(!s.history.canUndo)
        #expect(s.textDraft == nil)
        #expect(s.tool == nil)
    }

    @Test func returnInsertsNewline() {
        let s = F.run(F.typed("one\ntwo", in: Self.textState()), .commitText)
        #expect(F.textItems(s).map(\.string) == ["one\ntwo"])
        #expect(s.tool == .text)
    }

    @Test func clickElsewhereCommits() throws {
        let typed = F.typed("first", in: Self.textState())
        let s = F.run(typed, .mouseDown(displayID: F.mainID, point: CGPoint(x: 100, y: 500), clickCount: 1))
        #expect(F.textItems(s).map(\.string) == ["first"])
        let box = try #require(s.textDraft)
        #expect(box.topLeft == CGPoint(x: 100, y: 500))
        #expect(box.string.isEmpty)
        #expect(box.original == nil)
    }

    @Test func toolChangeCommits() {
        let s = F.run(F.typed("abc", in: Self.textState()), .selectTool(.pencil))
        #expect(F.textItems(s).map(\.string) == ["abc"])
        #expect(s.textDraft == nil)
        #expect(s.tool == .pencil)
    }

    @Test func exportCommitsOpenText() {
        let transition = EditorReducer.reduce(F.typed("abc", in: Self.textState()), .command(.save))
        #expect(transition.effect == .export(.save))
        #expect(F.textItems(transition.state).map(\.string) == ["abc"])
        #expect(transition.state.tool == nil)
    }

    @Test func committedTextSitsBelowTheClickPoint() throws {
        let s = F.run(F.typed("abc", at: CGPoint(x: 400, y: 400), in: Self.textState()), .commitText)
        let shape = try #require(F.textItems(s).first)
        #expect(shape.origin.x == 400)
        #expect(shape.origin.y < 400)
        #expect(shape.fontSize == 24)
        #expect(shape.color == .defaultRed)
    }

    @Test func clickOnExistingTextReopensIt() throws {
        let committed = F.run(F.typed("abc", in: Self.textState()), .commitText)
        let original = try #require(committed.document.items.first)
        let inside = CGPoint(x: original.bounds.midX, y: original.bounds.midY)
        let reopened = F.run(committed, .mouseDown(displayID: F.mainID, point: inside, clickCount: 1), .mouseUp(inside))
        let box = try #require(reopened.textDraft)
        #expect(box.original == original)
        #expect(box.string == "abc")
        #expect(reopened.annotations(on: F.mainID).isEmpty)

        let unchanged = F.run(reopened, .commitText)
        #expect(unchanged.history == committed.history)

        let edited = F.run(reopened, .textChanged("abcd"), .commitText)
        #expect(edited.document.items.count == 1)
        #expect(edited.document.items.first?.id == original.id)
        #expect(F.textItems(edited).map(\.string) == ["abcd"])
        #expect(edited.history.past.count == committed.history.past.count + 1)
    }

    @Test func reopenedTextClearedToEmptyIsRemoved() throws {
        let committed = F.run(F.typed("abc", in: Self.textState()), .commitText)
        let original = try #require(committed.document.items.first)
        let inside = CGPoint(x: original.bounds.midX, y: original.bounds.midY)
        let s = F.run(committed, .mouseDown(displayID: F.mainID, point: inside, clickCount: 1), .textChanged(" "), .commitText)
        #expect(s.document.items.isEmpty)
        #expect(s.history.past.count == 2)
    }

    @Test func dragOnBoxMarginMovesTheBox() throws {
        let typed = F.typed("abc", at: CGPoint(x: 400, y: 400), in: Self.textState())
        let margin = CGPoint(x: 398, y: 401)
        let s = F.run(
            typed,
            .mouseDown(displayID: F.mainID, point: margin, clickCount: 1),
            .mouseDragged(CGPoint(x: 408, y: 391)),
            .mouseUp(CGPoint(x: 418, y: 381)))
        let box = try #require(s.textDraft)
        #expect(box.topLeft == CGPoint(x: 420, y: 380))
        #expect(box.string == "abc")
        #expect(s.document.items.isEmpty)
        #expect(!s.isMouseDown)
    }

    @Test func moveTextBoxActionMovesTheBox() throws {
        let s = F.run(F.typed("x", at: CGPoint(x: 100, y: 100), in: Self.textState()), .moveTextBox(by: CGVector(dx: 5, dy: -5)))
        #expect(try #require(s.textDraft).topLeft == CGPoint(x: 105, y: 95))
    }

    @Test func textActionsWithoutOpenBoxAreNoOps() {
        let start = Self.textState()
        #expect(F.run(start, .textChanged("x"), .moveTextBox(by: CGVector(dx: 1, dy: 1)), .commitText) == start)
    }

    @Test func textDraftFrameHasMinimumWidthAndContainsMargin() {
        let box = TextDraft(displayID: F.mainID, topLeft: CGPoint(x: 10, y: 100), fontSize: 24, color: .defaultRed)
        #expect(box.frame.width == TextDraft.MIN_WIDTH)
        #expect(box.frame.maxY == 100)
        #expect(box.frame.height > 0)
        #expect(box.isOnDragMargin(CGPoint(x: 5, y: 100)))
        #expect(!box.isOnDragMargin(CGPoint(x: 3, y: 100)))
    }
}
