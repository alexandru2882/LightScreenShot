import CoreGraphics
import Testing
@testable import Core

@Suite struct ToolbarStateTests {
    typealias F = EditorFixture

    static let actionSize = CGSize(width: 150, height: 29)
    static let toolsSize = CGSize(width: 29, height: 225)
    static let sizeControlHeight: CGFloat = 40

    @Test func toolbarStateIsDerivedFromEditorState() {
        let s = F.run(F.state(tool: .arrow), .setColor(.defaultRed.withAlpha(0.5)))
        let bar = ToolbarState(s)
        #expect(bar.isVisible)
        #expect(bar.displayID == F.mainID)
        #expect(bar.activeTool == .arrow)
        #expect(bar.color == .defaultRed.withAlpha(0.5))
        #expect(!bar.canUndo)
        #expect(!bar.showsTextSizeControl)
        #expect(bar.fontSize == 24)
        #expect(bar == ToolbarState(s))
    }

    @Test func hiddenWithoutSelectionAndWhileMouseIsDown() {
        #expect(!ToolbarState(F.state(selection: nil)).isVisible)
        #expect(ToolbarState(F.state(selection: nil)).displayID == nil)
        let down = F.run(F.state(tool: .pencil), .mouseDown(displayID: F.mainID, point: .zero, clickCount: 1))
        #expect(!ToolbarState(down).isVisible)
        #expect(ToolbarState(F.run(down, .mouseUp(.zero))).isVisible)
    }

    @Test func canUndoFollowsHistoryAndOpenText() {
        let drawn = F.stroke(F.state(tool: .line), from: .zero, to: CGPoint(x: 40, y: 0))
        #expect(ToolbarState(drawn).canUndo)
        let typing = F.typed("a", in: F.state(tool: .text))
        #expect(ToolbarState(typing).canUndo)
    }

    @Test func textSizeControlShownWithTextToolAndShowsBoxSize() {
        let typing = F.run(F.typed("a", in: F.state(tool: .text)), .adjustFontSize(by: 10))
        let bar = ToolbarState(typing)
        #expect(bar.showsTextSizeControl)
        #expect(bar.fontSize == 34)
    }

    @Test func toolsSizeGrowsWithTextSizeControl() {
        let plain = ToolbarState(F.state(tool: .pencil))
        let text = ToolbarState(F.state(tool: .text))
        #expect(plain.toolsSize(base: Self.toolsSize, textSizeControlHeight: Self.sizeControlHeight) == Self.toolsSize)
        #expect(text.toolsSize(base: Self.toolsSize, textSizeControlHeight: Self.sizeControlHeight)
            == CGSize(width: 29, height: 265))
    }

    @Test func framesAreRecomputedWhenTextSizeControlToggles() throws {
        let plain = try #require(ToolbarState(F.state(tool: .pencil)).frames(
            actionSize: Self.actionSize, toolsBaseSize: Self.toolsSize, textSizeControlHeight: Self.sizeControlHeight))
        let text = try #require(ToolbarState(F.state(tool: .text)).frames(
            actionSize: Self.actionSize, toolsBaseSize: Self.toolsSize, textSizeControlHeight: Self.sizeControlHeight))
        #expect(plain.tools.height == 225)
        #expect(text.tools.height == 265)
        #expect(plain == ToolbarLayout.layout(
            selection: F.selectionRect, bounds: F.bounds, actionSize: Self.actionSize, toolsSize: Self.toolsSize))
    }

    @Test func framesAreNilWhenHidden() {
        #expect(ToolbarState(F.state(selection: nil)).frames(
            actionSize: Self.actionSize, toolsBaseSize: Self.toolsSize, textSizeControlHeight: Self.sizeControlHeight) == nil)
    }
}
