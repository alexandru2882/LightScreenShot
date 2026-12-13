import AppKit
import Core
import Testing
@testable import ScreenshotApp

@Suite("Overlay windows")
struct OverlayWindowTests {
    private let frame = CGRect(x: 100_000, y: 100_000, width: 400, height: 300)

    @Test func levelCollectionBehaviorAndKeyability() {
        let panel = OverlayPanel(frame: frame)

        #expect(panel.level == .screenSaver)
        #expect(panel.collectionBehavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]))
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.styleMask.contains(.borderless))
        #expect(panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(!panel.isFloatingPanel)
        #expect(!panel.hidesOnDeactivate)
        #expect(!panel.isReleasedWhenClosed)
        #expect(!panel.isMovable)
        #expect(panel.acceptsMouseMovedEvents)
        #expect(panel.frame == frame)
    }

    @Test func mouseEnteredMakesKeyUnlessColorPanelVisible() throws {
        let display = try #require(FakeDisplays.capture(TestDisplays.offscreenPrimary))
        let view = OverlayView(capture: display)
        var keyRequests = 0
        var actions: [EditorAction] = []
        var colorPanelVisible = false
        view.requestKey = { _ in keyRequests += 1 }
        view.onAction = { actions.append($0) }
        view.isColorPanelVisible = { colorPanelVisible }

        view.pointerEntered()
        colorPanelVisible = true
        view.pointerEntered()

        #expect(keyRequests == 1)
        #expect(actions == [.activateDisplay(TestDisplays.offscreenPrimary.displayID)])
    }

    /// An open text box keeps keyboard focus when the mouse crosses onto another display.
    @Test func pointerEnteredOnAnotherDisplayKeepsTheTextBoxWindowKey() throws {
        let first = TestDisplays.offscreenPrimary
        let second = TestDisplays.offscreenSecondary
        let firstView = OverlayView(capture: try #require(FakeDisplays.capture(first)))
        let secondView = OverlayView(capture: try #require(FakeDisplays.capture(second)))
        let screens = [first.displayID: firstView.bounds, second.displayID: secondView.bounds]
        let point = CGPoint(x: 40, y: 40)
        let editing = [
            EditorAction.selectTool(.text),
            .mouseDown(displayID: first.displayID, point: point, clickCount: 1),
            .mouseUp(point),
        ].reduce(EditorState.initial(captures: [:], screens: screens, color: .defaultRed)) {
            EditorReducer.reduce($0, $1).state
        }
        try #require(editing.textDraft?.displayID == first.displayID)
        var keyRequests: [CGDirectDisplayID] = []
        var actions: [EditorAction] = []
        for view in [firstView, secondView] {
            view.requestKey = { [id = view.displayID] _ in keyRequests.append(id) }
            view.onAction = { actions.append($0) }
            view.render(editing, options: OverlayOptions(saveAt1x: false, showShareButton: false))
        }

        secondView.pointerEntered()
        #expect(keyRequests.isEmpty)
        #expect(actions.isEmpty)

        firstView.pointerEntered()
        #expect(keyRequests == [first.displayID])
    }

    /// UI tests read the selection's frame (movement, full screen) from this child element.
    @Test func selectionIsExposedAsAnAccessibilityChildWithItsFrame() throws {
        let display = try #require(FakeDisplays.capture(TestDisplays.offscreenPrimary))
        let view = OverlayView(capture: display)
        let options = OverlayOptions(saveAt1x: false, showShareButton: false)
        let id = TestDisplays.offscreenPrimary.displayID
        let empty = EditorState.initial(captures: [id: display], screens: [id: view.bounds], color: .defaultRed)
        func selectionElement() -> NSAccessibilityElement? {
            (view.accessibilityChildren() ?? []).compactMap { $0 as? NSAccessibilityElement }
                .first { $0.accessibilityIdentifier() == OverlayView.SELECTION_ACCESSIBILITY_ID }
        }

        view.render(empty, options: options)
        #expect(selectionElement() == nil)

        let selected = [
            EditorAction.mouseDown(displayID: id, point: CGPoint(x: 10, y: 10), clickCount: 1),
            .mouseDragged(CGPoint(x: 110, y: 60)),
            .mouseUp(CGPoint(x: 110, y: 60)),
        ].reduce(empty) { EditorReducer.reduce($0, $1).state }
        view.render(selected, options: options)
        let element = try #require(selectionElement())
        #expect(element.accessibilityFrameInParentSpace() == CGRect(x: 10, y: 10, width: 100, height: 50))

        view.render(empty, options: options)
        #expect(selectionElement() == nil)
    }

    @Test func viewLayersAreOrderedImageAnnotationsDimChrome() throws {
        let display = try #require(FakeDisplays.capture(TestDisplays.offscreenPrimary))
        let view = OverlayView(capture: display)

        #expect(view.layerViews.map { String(describing: type(of: $0)) }
            == ["FrozenImageView", "AnnotationCanvasView", "DimView", "SelectionChromeView"])
        #expect(view.frame.size == TestDisplays.offscreenPrimary.frame.size)
    }

    @Test func frozenImageUsesCaptureScaleAndNearestFilter() throws {
        let display = try #require(FakeDisplays.capture(TestDisplays.offscreenPrimary, scale: 2))
        let view = OverlayView(capture: display)
        let layer = try #require(view.imageLayer)

        #expect(layer.contentsScale == 2)
        #expect(layer.magnificationFilter == .nearest)
        #expect(layer.contents != nil)
    }

    @Test func dimCoversEverythingWithoutSelectionAndCutsOutTheSelection() throws {
        let display = try #require(FakeDisplays.capture(TestDisplays.offscreenPrimary))
        let view = OverlayView(capture: display)
        let options = OverlayOptions(saveAt1x: false, showShareButton: false)
        let id = TestDisplays.offscreenPrimary.displayID
        let empty = EditorState.initial(captures: [id: display], screens: [id: view.bounds], color: .defaultRed)

        view.render(empty, options: options)
        #expect(view.dimHole == nil)

        let selected = [
            EditorAction.mouseDown(displayID: id, point: CGPoint(x: 10, y: 10), clickCount: 1),
            .mouseDragged(CGPoint(x: 110, y: 60)),
            .mouseUp(CGPoint(x: 110, y: 60)),
        ].reduce(empty) { EditorReducer.reduce($0, $1).state }
        view.render(selected, options: options)
        #expect(view.dimHole == CGRect(x: 10, y: 10, width: 100, height: 50))
    }
}

/// Captured displays built from the fake provider's image, synchronously.
enum FakeDisplays {
    static func capture(_ screen: ScreenDescriptor, scale: CGFloat = 2) -> CapturedDisplay? {
        let width = Int(screen.frame.width * scale)
        let height = Int(screen.frame.height * scale)
        return FakeCaptureImage.make(width: width, height: height).map { CapturedDisplay(screen: screen, image: $0) }
    }
}
