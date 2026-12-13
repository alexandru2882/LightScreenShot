import CoreGraphics
import Testing
@testable import Core

@Suite struct OverlaySessionTests {
    typealias F = EditorFixture

    @Test func newSelectionOnOneScreenClearsOthers() throws {
        let onMain = F.state()
        #expect(onMain.selection?.displayID == F.mainID)
        let onOther = F.select(CGRect(x: 10, y: 10, width: 50, height: 50), on: F.otherID, in: onMain)
        let selection = try #require(onOther.selection)
        #expect(selection.displayID == F.otherID)
        #expect(selection.selection?.rect == CGRect(x: 10, y: 10, width: 50, height: 50))
    }

    @Test func plainClickOnAnotherScreenLeavesNoSelection() {
        let p = CGPoint(x: 20, y: 20)
        let s = F.run(F.state(), .mouseDown(displayID: F.otherID, point: p, clickCount: 1), .mouseUp(p))
        #expect(s.selection == nil)
        #expect(!ToolbarState(s).isVisible)
    }

    @Test func initialStateIsCleanAndUsesPreferenceColor() {
        let blue = RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)
        let s = EditorState.initial(captures: [:], screens: [F.mainID: F.bounds], color: blue)
        #expect(s.color == blue)
        #expect(s.tool == nil)
        #expect(s.selection == nil)
        #expect(s.lineWidth == CoreConstants.DEFAULT_LINE_WIDTH)
        #expect(s.history == History(AnnotationDocument.empty))
        #expect(s.draft == nil)
        #expect(s.textDraft == nil)
        #expect(!s.isMouseDown)
        #expect(s.activeDisplayID == nil)
    }

    @Test func initialStateCarriesWidthAndFontSizeOfTheAppRun() {
        let s = EditorState.initial(
            captures: [:], screens: [F.mainID: F.bounds], color: .defaultRed, lineWidth: 10, fontSize: 40)
        #expect(s.lineWidth == 10)
        #expect(s.fontSize == 40)
        #expect(s.tool == nil)
        #expect(s.selection == nil)
        #expect(s.history == History(AnnotationDocument.empty))
    }

    @Test func initialStateClampsCarriedWidthAndFontSize() {
        let low = EditorState.initial(captures: [:], screens: [:], color: .defaultRed, lineWidth: 0, fontSize: 1)
        let high = EditorState.initial(captures: [:], screens: [:], color: .defaultRed, lineWidth: 999, fontSize: 999)
        #expect(low.lineWidth == CoreConstants.LINE_WIDTH_RANGE.lowerBound)
        #expect(low.fontSize == CoreConstants.FONT_SIZE_RANGE.lowerBound)
        #expect(high.lineWidth == CoreConstants.LINE_WIDTH_RANGE.upperBound)
        #expect(high.fontSize == CoreConstants.FONT_SIZE_RANGE.upperBound)
    }

    @Test func initialStateWithoutWidthAndFontSizeUsesDefaults() {
        let s = EditorState.initial(captures: [:], screens: [:], color: .defaultRed)
        #expect(s.lineWidth == CoreConstants.DEFAULT_LINE_WIDTH)
        #expect(s.fontSize == CoreConstants.DEFAULT_FONT_SIZE)
    }

    @Test func captureScaleSnapsSelection() throws {
        let image = try #require(EditorFixture.image(width: 1600, height: 1200))
        let display = CapturedDisplay(screen: ScreenDescriptor(displayID: F.mainID, frame: F.bounds), image: image)
        let start = EditorState.initial(captures: [F.mainID: display], screens: [F.mainID: F.bounds], color: .defaultRed)
        let s = F.select(CGRect(x: 10.3, y: 10.3, width: 20.4, height: 20.4), in: start)
        #expect(try #require(s.selection?.selection).rect == CGRect(x: 10.5, y: 10.5, width: 20, height: 20))
    }

    @Test func equalityComparesCapturesByScreenAndImageIdentity() throws {
        let a = try #require(EditorFixture.image(width: 8, height: 6))
        let b = try #require(EditorFixture.image(width: 8, height: 6))
        let screen = ScreenDescriptor(displayID: F.mainID, frame: F.bounds)
        func state(_ image: CGImage) -> EditorState {
            EditorState.initial(captures: [F.mainID: CapturedDisplay(screen: screen, image: image)],
                                screens: [F.mainID: F.bounds], color: .defaultRed)
        }
        #expect(state(a) == state(a))
        #expect(state(a) != state(b))
        #expect(state(a) != F.initial())
        let otherKey = EditorState.initial(
            captures: [F.otherID: CapturedDisplay(screen: screen, image: a)],
            screens: [F.mainID: F.bounds], color: .defaultRed)
        #expect(state(a) != otherKey)
    }
}
