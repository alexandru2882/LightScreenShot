import AppKit
import Core
import Testing
@testable import ScreenshotApp

@Suite("Toolbars", .serialized)
struct ToolbarControllerTests {
    private let id = TestDisplays.offscreenPrimary.displayID

    private func selected(share: Bool = false) async throws -> (CoordinatorHarness, OverlayController) {
        let harness = CoordinatorHarness.withRealOverlays()
        harness.seams.preferences.showShareButton = share
        #expect(await harness.startEditing())
        harness.coordinator.send(.mouseDown(displayID: id, point: CGPoint(x: 100, y: 100), clickCount: 1))
        harness.coordinator.send(.mouseDragged(CGPoint(x: 250, y: 200)))
        return (harness, try #require(harness.lastController))
    }

    @Test func toolbarsAppearAfterSelectionAndHideDuringDrag() async throws {
        let (harness, controller) = try await selected()
        let toolbars = controller.toolbars
        #expect(toolbars.action.isHidden && toolbars.tools.isHidden)

        harness.coordinator.send(.mouseUp(CGPoint(x: 250, y: 200)))

        #expect(!toolbars.action.isHidden && !toolbars.tools.isHidden)
        #expect(toolbars.action.superview === controller.view(for: id))
        let state = try #require(harness.coordinator.state)
        let expected = try #require(ToolbarState(state).frames(
            actionSize: toolbars.action.frame.size, toolsBaseSize: ToolsToolbarView.BASE_SIZE,
            textSizeControlHeight: ToolsToolbarView.TEXT_SIZE_CONTROL_HEIGHT))
        #expect(toolbars.action.frame == expected.action)
        #expect(toolbars.tools.frame == expected.tools)

        harness.coordinator.send(.mouseDown(displayID: id, point: CGPoint(x: 150, y: 150), clickCount: 1))
        #expect(toolbars.action.isHidden && toolbars.tools.isHidden)
        harness.coordinator.cancel()
    }

    @Test func actionButtonsSendCommandsInOriginalOrder() async throws {
        let (harness, controller) = try await selected()
        harness.coordinator.send(.mouseUp(CGPoint(x: 250, y: 200)))
        let bar = controller.toolbars.action

        #expect(bar.buttonIdentifiers == ["overlay.action.print", "overlay.action.copy", "overlay.action.save", "overlay.action.close"])
        bar.button(.close)?.performClick(nil)

        #expect(harness.coordinator.phase == .idle)
    }

    @Test func copyButtonExports() async throws {
        let (harness, controller) = try await selected()
        harness.coordinator.send(.mouseUp(CGPoint(x: 250, y: 200)))

        controller.toolbars.action.button(.copy)?.performClick(nil)

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.seams.exporter.actions == [.copy])
    }

    @Test func shareButtonShownOnlyWhenEnabledAndAnchorsInScreenCoordinates() async throws {
        let (harness, controller) = try await selected(share: true)
        harness.coordinator.send(.mouseUp(CGPoint(x: 250, y: 200)))
        let bar = controller.toolbars.action
        let share = try #require(bar.button(.share))

        #expect(bar.buttonIdentifiers.first == "overlay.action.share")
        let local = share.convert(share.bounds, to: nil)
        let origin = TestDisplays.offscreenPrimary.frame.origin
        #expect(controller.shareAnchor == local.offsetBy(dx: origin.x, dy: origin.y))
        harness.coordinator.cancel()
    }

    @Test func toolButtonsSelectAndDeselectTools() async throws {
        let (harness, controller) = try await selected()
        harness.coordinator.send(.mouseUp(CGPoint(x: 250, y: 200)))
        let tools = controller.toolbars.tools

        #expect(tools.toolIdentifiers.count == Tool.allCases.count)
        tools.button(for: .arrow)?.performClick(nil)
        #expect(harness.coordinator.state?.tool == .arrow)
        #expect(tools.button(for: .arrow)?.state == .on)
        tools.button(for: .arrow)?.performClick(nil)
        #expect(harness.coordinator.state?.tool == nil)
        #expect(tools.button(for: .arrow)?.state == .off)
        harness.coordinator.cancel()
    }

    @Test func undoButtonEnabledOnlyWithSomethingToUndo() async throws {
        let (harness, controller) = try await selected()
        harness.coordinator.send(.mouseUp(CGPoint(x: 250, y: 200)))
        let tools = controller.toolbars.tools
        #expect(tools.undoButton.isEnabled == false)

        harness.coordinator.send(.selectTool(.rectangle))
        harness.coordinator.send(.mouseDown(displayID: id, point: CGPoint(x: 120, y: 120), clickCount: 1))
        harness.coordinator.send(.mouseUp(CGPoint(x: 160, y: 160)))
        #expect(tools.undoButton.isEnabled)

        tools.undoButton.performClick(nil)
        #expect(harness.coordinator.state?.document.items.isEmpty == true)
        harness.coordinator.cancel()
    }

    @Test func textSizeControlShownWithTextToolAndRelaysOut() async throws {
        let (harness, controller) = try await selected()
        harness.coordinator.send(.mouseUp(CGPoint(x: 250, y: 200)))
        let tools = controller.toolbars.tools
        let baseHeight = tools.frame.height
        #expect(tools.textSizeControl.isHidden)

        harness.coordinator.send(.selectTool(.text))

        #expect(!tools.textSizeControl.isHidden)
        #expect(tools.frame.height == baseHeight + ToolsToolbarView.TEXT_SIZE_CONTROL_HEIGHT)
        tools.fontLargerButton.performClick(nil)
        #expect(harness.coordinator.state?.fontSize == CoreConstants.DEFAULT_FONT_SIZE + 1)
        harness.coordinator.cancel()
    }

    @Test func colorSwatchShowsTheCurrentColor() async throws {
        let (harness, controller) = try await selected()
        harness.coordinator.send(.mouseUp(CGPoint(x: 250, y: 200)))
        let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)

        harness.coordinator.send(.setColor(green))

        #expect(controller.toolbars.tools.swatchColor == green)
        harness.coordinator.cancel()
    }
}
