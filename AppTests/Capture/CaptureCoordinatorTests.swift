import AppKit
import Core
import Testing
@testable import ScreenshotApp

@Suite("CaptureCoordinator")
struct CaptureCoordinatorTests {
    @Test func capturesEveryDisplayOncePerSession() async throws {
        let provider = ScriptedCaptureProvider()
        let harness = CoordinatorHarness(provider: provider)

        #expect(await harness.startEditing())

        let calls = await provider.log.calls
        #expect(calls.count == 1)
        #expect(calls.first?.map(\.displayID) == [1, 2])
        let shown = try #require(harness.lastOverlay?.shownStates.first)
        #expect(Set(shown.captures.keys) == [1, 2])
        #expect(shown.screenBounds[2] == CGRect(x: 0, y: 0, width: 320, height: 200))
        #expect(harness.madeOverlays.count == 1)
    }

    @Test func secondRequestWhileActiveIsIgnored() async {
        let gate = CaptureGate()
        let provider = ScriptedCaptureProvider(gate: gate)
        let harness = CoordinatorHarness(provider: provider)

        harness.coordinator.requestCapture(from: .hotkey)
        harness.coordinator.requestCapture(from: .menu)
        #expect(harness.coordinator.phase == .capturing)
        await gate.open()
        #expect(await waitUntil { harness.coordinator.phase == .editing })
        harness.coordinator.requestCapture(from: .reopen)

        #expect(await provider.log.calls.count == 1)
        #expect(harness.madeOverlays.count == 1)
        #expect(harness.coordinator.isActive)
    }

    @Test func permissionDeniedShowsOnboardingAndNoOverlay() async {
        let provider = ScriptedCaptureProvider()
        let harness = CoordinatorHarness(provider: provider, permissionGranted: false)

        harness.coordinator.requestCapture(from: .hotkey)

        #expect(harness.coordinator.phase == .idle)
        #expect(harness.seams.windows.shown == [.onboarding])
        #expect(harness.madeOverlays.isEmpty)
        #expect(await provider.log.calls.isEmpty)
        #expect(harness.seams.alerts.presented.isEmpty)
    }

    @Test func captureDeclinedDuringSessionRoutesToOnboarding() async {
        let provider = FakeCaptureProvider(behavior: .fail(.permissionDenied))
        let harness = CoordinatorHarness(provider: provider)

        harness.coordinator.requestCapture(from: .hotkey)

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.seams.windows.shown == [.onboarding])
        #expect(harness.seams.alerts.presented.isEmpty)
    }

    @Test func cancelDuringCaptureDiscardsResult() async throws {
        let gate = CaptureGate()
        let harness = CoordinatorHarness(provider: ScriptedCaptureProvider(gate: gate))

        harness.coordinator.requestCapture(from: .hotkey)
        harness.coordinator.cancel()
        #expect(harness.coordinator.phase == .idle)
        await gate.open()
        let task = try #require(harness.coordinator.captureTask, "kept after cancel so tests can await it")
        await task.value   // the late result has been handled

        #expect(harness.coordinator.phase == .idle)
        #expect(harness.madeOverlays.isEmpty)
        #expect(harness.seams.alerts.presented.isEmpty)
    }

    @Test func timeoutReturnsToIdleWithAlert() async {
        let harness = CoordinatorHarness(
            provider: FakeCaptureProvider(behavior: .hang), timeout: .milliseconds(30))

        harness.coordinator.requestCapture(from: .hotkey)

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.seams.alerts.presented == ["captureTimedOut"])
        #expect(harness.madeOverlays.isEmpty)
    }

    @Test func defaultTimeoutIsCoreCaptureTimeout() {
        #expect(CaptureCoordinator.Environment.DEFAULT_TIMEOUT == .seconds(CoreConstants.CAPTURE_TIMEOUT))
    }

    @Test func captureFailureShowsAlertAndReturnsToIdle() async {
        let harness = CoordinatorHarness(provider: FakeCaptureProvider(behavior: .fail(.captureFailed("boom"))))

        harness.coordinator.requestCapture(from: .hotkey)

        #expect(await waitUntil { harness.coordinator.phase == .idle })
        #expect(harness.seams.alerts.presented == ["captureFailed"])
    }

    @Test func noScreensShowsNoDisplaysAlert() {
        let harness = CoordinatorHarness(screens: [])

        harness.coordinator.requestCapture(from: .hotkey)

        #expect(harness.coordinator.phase == .idle)
        #expect(harness.seams.alerts.presented == ["noDisplays"])
    }

    @Test func escapeWithoutToolCancelsAndClosesOverlay() async throws {
        let harness = CoordinatorHarness()
        #expect(await harness.startEditing())
        let overlay = try #require(harness.lastOverlay)

        overlay.send(.command(.escape))

        #expect(harness.coordinator.phase == .idle)
        #expect(overlay.closeCount == 1)
        #expect(harness.coordinator.state == nil)
    }

    @Test func overlayReceivesEveryNewState() async throws {
        let harness = CoordinatorHarness()
        #expect(await harness.startEditing())
        let overlay = try #require(harness.lastOverlay)

        overlay.send(.selectTool(.arrow))

        #expect(overlay.updates.last?.tool == .arrow)
        #expect(harness.coordinator.state?.tool == .arrow)
    }

    @Test func beepEffectBeeps() async throws {
        let harness = CoordinatorHarness()
        #expect(await harness.startEditing())

        harness.lastOverlay?.send(.command(.copy))   // no selection yet (F17)

        #expect(harness.beepCount == 1)
        #expect(harness.coordinator.phase == .editing)
    }

    @Test func overlayOptionsComeFromPreferences() async throws {
        let harness = CoordinatorHarness()
        harness.seams.preferences.saveAt1x = true
        harness.seams.preferences.showShareButton = true

        #expect(await harness.startEditing())

        let options = try #require(harness.lastOverlay?.shownOptions.first)
        #expect(options.saveAt1x)
        #expect(options.showsShareButton == OverlayOptions.isShareCompiledIn)
    }

    /// Plan §3.8, §10 #5, H13: width and font size last for the app run, are never saved.
    @Test func widthAndFontSizeSurviveAcrossSessionsButNotRelaunch() async throws {
        let harness = CoordinatorHarness()
        #expect(await harness.startEditing())
        let first = try #require(harness.lastOverlay)
        first.send(.command(.adjustWidth(by: 7)))
        first.send(.adjustFontSize(by: 16))
        first.send(.command(.escape))

        #expect(await harness.startEditing())
        let second = try #require(harness.lastOverlay)
        #expect(second.shownStates.first?.lineWidth == 10)
        #expect(second.shownStates.first?.fontSize == 40)
        second.send(.command(.adjustWidth(by: 2)))
        second.send(.mouseDown(displayID: 1, point: CGPoint(x: 10, y: 10), clickCount: 1))
        second.send(.mouseDragged(CGPoint(x: 60, y: 60)))
        second.send(.mouseUp(CGPoint(x: 60, y: 60)))
        second.send(.command(.copy))
        #expect(await waitUntil { harness.coordinator.phase == .idle })

        #expect(await harness.startEditing())
        #expect(harness.lastOverlay?.shownStates.first?.lineWidth == 12)
        #expect(harness.lastOverlay?.shownStates.first?.fontSize == 40)

        let relaunched = CoordinatorHarness()
        #expect(await relaunched.startEditing())
        #expect(relaunched.lastOverlay?.shownStates.first?.lineWidth == CoreConstants.DEFAULT_LINE_WIDTH)
        #expect(relaunched.lastOverlay?.shownStates.first?.fontSize == CoreConstants.DEFAULT_FONT_SIZE)
    }

    @Test func requestAfterSessionEndsStartsANewSession() async {
        let harness = CoordinatorHarness()
        #expect(await harness.startEditing())
        harness.coordinator.cancel()

        #expect(await harness.startEditing())
        #expect(harness.madeOverlays.count == 2)
    }
}
