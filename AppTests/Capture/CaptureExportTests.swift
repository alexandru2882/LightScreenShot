import AppKit
import Core
import Testing
@testable import ScreenshotApp

/// Capture → Export seam: request building, overlay closing order, errors (plan §4.9.1, SEAMS.md).
@Suite("Capture export flow")
struct CaptureExportTests {
    private let selection = CGRect(x: 10, y: 20, width: 100, height: 50)

    /// Drags a selection on display 1 and draws one arrow there and one on display 2.
    private func editedHarness() async throws -> (CoordinatorHarness, FakeOverlayPresenter) {
        let harness = CoordinatorHarness()
        #expect(await harness.startEditing())
        let overlay = try #require(harness.lastOverlay)
        overlay.send(.mouseDown(displayID: 1, point: CGPoint(x: 10, y: 20), clickCount: 1))
        overlay.send(.mouseDragged(CGPoint(x: 110, y: 70)))
        overlay.send(.mouseUp(CGPoint(x: 110, y: 70)))
        overlay.send(.selectTool(.arrow))
        overlay.send(.mouseDown(displayID: 1, point: CGPoint(x: 20, y: 30), clickCount: 1))
        overlay.send(.mouseUp(CGPoint(x: 60, y: 60)))
        overlay.send(.mouseDown(displayID: 2, point: CGPoint(x: 20, y: 30), clickCount: 1))
        overlay.send(.mouseUp(CGPoint(x: 60, y: 60)))
        return (harness, overlay)
    }

    @Test func requestUsesSelectionDisplayAndItsAnnotationsOnly() async throws {
        let (harness, _) = try await editedHarness()
        let state = try #require(harness.coordinator.state)

        let request = try #require(ExportRequestBuilder.request(from: state, outputScale: .oneX))

        #expect(request.selection == selection)
        #expect(request.capture.screen.displayID == 1)
        #expect(request.annotations.items.count == 1)
        #expect(request.annotations.items.allSatisfy { $0.displayID == 1 })
        #expect(request.outputScale == .oneX)
    }

    @Test func requestIsNilWithoutSelection() {
        let state = EditorState.initial(captures: [:], screens: [1: CGRect(x: 0, y: 0, width: 10, height: 10)], color: .defaultRed)
        #expect(ExportRequestBuilder.request(from: state, outputScale: .native)?.selection == nil)
    }

    @Test func copyClosesOverlayThenPerformsAndReturnsToIdle() async throws {
        let (harness, overlay) = try await editedHarness()

        overlay.send(.command(.copy))

        #expect(overlay.closeCount == 1)
        #expect(harness.coordinator.phase == .exporting)
        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.seams.exporter.actions == [.copy])
        #expect(harness.activation.events.isEmpty)
    }

    @Test func saveActivatesForTheModalAndRestoresAfter() async throws {
        let (harness, overlay) = try await editedHarness()

        overlay.send(.command(.save))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.seams.exporter.actions == [.save])
        #expect(harness.activation.events == ["activate", "restore"])
    }

    @Test func shareUsesTheOverlayAnchor() async throws {
        let (harness, overlay) = try await editedHarness()
        let anchor = CGRect(x: 300, y: 10, width: 30, height: 29)
        overlay.shareAnchor = anchor

        overlay.send(.export(.share))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.seams.exporter.actions == [.share(anchor: anchor)])
    }

    /// A chosen service shows its own UI after the picker returns; focus must stay with it.
    @Test func shareWithChosenServiceDoesNotRestoreThePreviousApp() async throws {
        let (harness, overlay) = try await editedHarness()

        overlay.send(.export(.share))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.activation.events == ["activate"])
    }

    @Test func dismissedSharePickerRestoresThePreviousApp() async throws {
        let (harness, overlay) = try await editedHarness()
        harness.seams.exporter.result = .success(.cancelled)

        overlay.send(.export(.share))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.activation.events == ["activate", "restore"])
    }

    @Test func failedShareRestoresThePreviousApp() async throws {
        let (harness, overlay) = try await editedHarness()
        harness.seams.exporter.result = .failure(.encodeFailed)

        overlay.send(.export(.share))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.activation.events == ["activate", "restore"])
    }

    @Test func shareWithoutButtonAnchorsOnTheSelectionInScreenCoordinates() async throws {
        let (harness, overlay) = try await editedHarness()

        overlay.send(.export(.share))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        // Display 1 sits at the global origin, so the selection rect is already global.
        #expect(harness.seams.exporter.actions == [.share(anchor: selection)])
    }

    @Test func exportFailureShowsAlertAfterOverlayClosed() async throws {
        let (harness, overlay) = try await editedHarness()
        harness.seams.exporter.result = .failure(.encodeFailed)

        overlay.send(.command(.print))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(overlay.closeCount == 1)
        #expect(harness.seams.alerts.presented == ["encodeFailed"])
    }

    @Test func cancelledPanelIsNotAnError() async throws {
        let (harness, overlay) = try await editedHarness()
        harness.seams.exporter.result = .success(.cancelled)

        overlay.send(.command(.save))

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.seams.alerts.presented.isEmpty)
    }

    @Test func requestsDuringExportAreIgnored() async throws {
        let (harness, overlay) = try await editedHarness()

        overlay.send(.command(.copy))
        harness.coordinator.requestCapture(from: .hotkey)

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.madeOverlays.count == 1)
    }

    @Test func exportCommitsOpenTextBeforeBuildingTheRequest() async throws {
        let harness = CoordinatorHarness()
        #expect(await harness.startEditing())
        let overlay = try #require(harness.lastOverlay)
        overlay.send(.activateDisplay(1))
        overlay.send(.command(.toggleFullscreen))
        overlay.send(.selectTool(.text))
        overlay.send(.mouseDown(displayID: 1, point: CGPoint(x: 50, y: 100), clickCount: 1))
        overlay.send(.mouseUp(CGPoint(x: 50, y: 100)))
        overlay.send(.textChanged("Hello"))

        overlay.send(.command(.copy))

        let committed = try #require(overlay.updates.last)
        #expect(committed.textDraft == nil)
        #expect(committed.document.items.count == 1)
        #expect(await waitUntil { harness.coordinator.phase == .idle })
    }

    @Test func colorPersistsAcrossSessionsAndScreens() async throws {
        let harness = CoordinatorHarness()
        let blue = RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)
        #expect(await harness.startEditing())
        harness.lastOverlay?.send(.setColor(blue))
        harness.coordinator.cancel()

        #expect(harness.seams.preferences.annotationColor == blue)
        #expect(await harness.startEditing())
        #expect(harness.lastOverlay?.shownStates.first?.color == blue)
    }
}
