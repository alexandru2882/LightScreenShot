import AppKit
import Core
import Testing
@testable import ScreenshotApp

/// Coordinator + real `OverlayController` on off-screen fake displays.
@Suite("Overlay session", .serialized)
struct OverlaySessionTests {
    private let first = TestDisplays.offscreenPrimary.displayID
    private let second = TestDisplays.offscreenSecondary.displayID

    private func editing() async throws -> (CoordinatorHarness, OverlayController) {
        let harness = CoordinatorHarness.withRealOverlays()
        #expect(await harness.startEditing())
        return (harness, try #require(harness.lastController))
    }

    private func drag(_ harness: CoordinatorHarness, on id: CGDirectDisplayID, from a: CGPoint, to b: CGPoint) {
        harness.coordinator.send(.mouseDown(displayID: id, point: a, clickCount: 1))
        harness.coordinator.send(.mouseDragged(b))
        harness.coordinator.send(.mouseUp(b))
    }

    @Test func onePanelPerCaptureIsShownAtScreenSaverLevel() async throws {
        let (harness, controller) = try await editing()

        #expect(controller.panels.count == 2)
        #expect(controller.panels.allSatisfy { $0.isVisible && $0.level == .screenSaver })
        #expect(controller.panels.map(\.frame) == TestDisplays.offscreenBoth.map(\.frame))
        harness.coordinator.cancel()
    }

    @Test func escClosesEveryPanelBeforeTheHandlerReturns() async throws {
        let (harness, controller) = try await editing()
        let panels = controller.panels
        let view = try #require(controller.view(for: first))

        view.handleKeyDown(KeyInput(keyCode: KeyCode.ESCAPE, modifiers: [], isRepeat: false))

        #expect(harness.coordinator.phase == .idle)
        #expect(panels.allSatisfy { !$0.isVisible })
        #expect(controller.panels.isEmpty)
    }

    @Test func screenParametersChangeCancelsSession() async throws {
        let (harness, controller) = try await editing()
        let panels = controller.panels

        harness.notifications.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)

        #expect(harness.coordinator.phase == .idle)
        #expect(panels.allSatisfy { !$0.isVisible })
    }

    @Test func screenParametersChangeDuringCaptureCancelsIt() async throws {
        let gate = CaptureGate()
        let harness = CoordinatorHarness(provider: ScriptedCaptureProvider(gate: gate))
        harness.coordinator.requestCapture(from: .hotkey)

        harness.notifications.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        await gate.open()
        let task = try #require(harness.coordinator.captureTask, "kept after cancel so tests can await it")
        await task.value   // the late result has been handled

        #expect(harness.coordinator.phase == .idle)
        #expect(harness.madeOverlays.isEmpty)
    }

    @Test func newSelectionOnOneScreenClearsOthers() async throws {
        let (harness, controller) = try await editing()
        drag(harness, on: first, from: CGPoint(x: 10, y: 10), to: CGPoint(x: 60, y: 60))
        #expect(controller.view(for: first)?.dimHole != nil)

        drag(harness, on: second, from: CGPoint(x: 20, y: 20), to: CGPoint(x: 80, y: 70))

        #expect(harness.coordinator.state?.selection?.displayID == second)
        #expect(controller.view(for: first)?.dimHole == nil)
        #expect(controller.view(for: second)?.dimHole == CGRect(x: 20, y: 20, width: 60, height: 50))
        harness.coordinator.cancel()
    }

    @Test func sessionEndTearsDownTextEditor() async throws {
        let (harness, controller) = try await editing()
        harness.coordinator.send(.selectTool(.text))
        harness.coordinator.send(.mouseDown(displayID: first, point: CGPoint(x: 50, y: 200), clickCount: 1))
        harness.coordinator.send(.mouseUp(CGPoint(x: 50, y: 200)))
        let box = try #require(controller.textBox)
        #expect(box.superview === controller.view(for: first))

        harness.coordinator.cancel()

        #expect(controller.textBox == nil)
        #expect(box.superview == nil)
    }

    @Test func typingInTheTextBoxUpdatesTheDraftAndEscCommits() async throws {
        let (harness, controller) = try await editing()
        harness.coordinator.send(.selectTool(.text))
        harness.coordinator.send(.mouseDown(displayID: first, point: CGPoint(x: 50, y: 200), clickCount: 1))
        harness.coordinator.send(.mouseUp(CGPoint(x: 50, y: 200)))
        let box = try #require(controller.textBox)

        box.textView.insertText("Hi", replacementRange: NSRange(location: 0, length: 0))
        #expect(harness.coordinator.state?.textDraft?.string == "Hi")
        _ = box.textView.delegate?.textView?(box.textView, doCommandBy: #selector(NSResponder.cancelOperation(_:)))

        #expect(harness.coordinator.state?.textDraft == nil)
        #expect(harness.coordinator.state?.tool == nil)
        #expect(harness.coordinator.state?.document.items.count == 1)
        #expect(controller.textBox == nil)
        harness.coordinator.cancel()
    }

    @Test func textBoxFollowsColorAndFontSize() async throws {
        let (harness, controller) = try await editing()
        harness.coordinator.send(.selectTool(.text))
        harness.coordinator.send(.mouseDown(displayID: first, point: CGPoint(x: 50, y: 200), clickCount: 1))
        harness.coordinator.send(.mouseUp(CGPoint(x: 50, y: 200)))
        harness.coordinator.send(.adjustFontSize(by: 6))
        harness.coordinator.send(.setColor(RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)))
        let box = try #require(controller.textBox)

        #expect(box.textView.font?.pointSize == 30)
        #expect(box.textView.textColor?.usingColorSpace(.sRGB)?.blueComponent == 1)
        harness.coordinator.cancel()
    }

    @Test func returnInsertsNewlineInTheTextBox() async throws {
        let (harness, controller) = try await editing()
        harness.coordinator.send(.selectTool(.text))
        harness.coordinator.send(.mouseDown(displayID: first, point: CGPoint(x: 50, y: 200), clickCount: 1))
        harness.coordinator.send(.mouseUp(CGPoint(x: 50, y: 200)))
        let box = try #require(controller.textBox)

        box.textView.insertText("a", replacementRange: NSRange(location: 0, length: 0))
        box.textView.insertNewline(nil)
        box.textView.insertText("b", replacementRange: NSRange(location: 2, length: 0))

        #expect(harness.coordinator.state?.textDraft?.string == "a\nb")
        harness.coordinator.cancel()
    }

    @Test func annotationsAndBadgeAreRendered() async throws {
        let (harness, controller) = try await editing()
        drag(harness, on: first, from: CGPoint(x: 10, y: 10), to: CGPoint(x: 110, y: 60))
        harness.coordinator.send(.selectTool(.rectangle))
        drag(harness, on: first, from: CGPoint(x: 20, y: 20), to: CGPoint(x: 50, y: 50))
        let view = try #require(controller.view(for: first))

        #expect(view.renderedAnnotationCount == 1)
        #expect(view.badgeText == "200x100")   // fake capture is 2×
        harness.coordinator.cancel()
    }
}
