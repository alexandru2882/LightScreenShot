import AppKit
import Core

/// The capture session engine (plan §3.5, §3.8, D6): one session at a time, permission check,
/// frozen capture of every display with a timeout, overlays, editing through `EditorReducer`,
/// export through the Export seam, and cancel on Esc / Close / screen-configuration change.
///
/// Every exit path (success, cancel, error) leaves `.idle` with the overlays closed; the overlay
/// presenter restores the cursor and the colour panel on close.
final class CaptureCoordinator: CaptureRequesting {
    /// Collaborators that are not seams of `AppEnvironment`; `.live` in the app, fakes in tests.
    struct Environment {
        static let DEFAULT_TIMEOUT = Duration.seconds(CoreConstants.CAPTURE_TIMEOUT)

        let screens: any ScreenListing
        let makeOverlay: () -> any OverlayPresenting
        let activation: any ModalActivating
        let notificationCenter: NotificationCenter
        let timeout: Duration
        let beep: () -> Void

        static func live() -> Environment {
            Environment(
                screens: LiveScreenListing(),
                makeOverlay: { OverlayController() },
                activation: LiveModalActivation(),
                notificationCenter: .default,
                timeout: DEFAULT_TIMEOUT,
                beep: { NSSound.beep() })
        }
    }

    private(set) var phase: CapturePhase = .idle
    /// The session's single source of truth while editing (plan §3.8).
    private(set) var state: EditorState?
    var isActive: Bool { phase != .idle }

    let provider: any ScreenCaptureProviding
    let permission: any ScreenPermissionChecking
    let windows: any WindowPresenting
    let alerts: any AlertPresenting
    let exporter: any ExportActionPerforming
    let preferences: PreferencesStore
    let environment: Environment

    /// Line width and font size of the last session: they last for the app run and are never
    /// saved (plan §3.8, §10 #5, H13). In memory only.
    private(set) var lastLineWidth = CoreConstants.DEFAULT_LINE_WIDTH
    private(set) var lastFontSize = CoreConstants.DEFAULT_FONT_SIZE

    /// Incremented whenever a session starts or ends, so late results of an old session are dropped.
    private var sessionID = 0
    /// The latest capture; cancelled when the session ends but kept, so tests can await the
    /// handling of a late result.
    private(set) var captureTask: Task<Void, Never>?
    private var timeoutTask: Task<Void, Never>?
    private var screenObserver: (any NSObjectProtocol)?
    var overlay: (any OverlayPresenting)?

    init(
        provider: any ScreenCaptureProviding,
        permission: any ScreenPermissionChecking,
        windows: any WindowPresenting,
        alerts: any AlertPresenting,
        exporter: any ExportActionPerforming,
        preferences: PreferencesStore,
        environment: Environment = .live()
    ) {
        self.provider = provider
        self.permission = permission
        self.windows = windows
        self.alerts = alerts
        self.exporter = exporter
        self.preferences = preferences
        self.environment = environment
    }

    // MARK: - CaptureRequesting

    func requestCapture(from trigger: CaptureTrigger) {
        guard phase == .idle else {
            Log.capture.info("capture request (\(String(describing: trigger), privacy: .public)) ignored: busy")
            return
        }
        guard permission.isGranted else {
            Log.capture.info("capture request without Screen Recording access; showing onboarding")
            windows.showOnboarding()
            return
        }
        let screens = environment.screens.currentScreens()
        guard !screens.isEmpty else {
            present(.noDisplays)
            return
        }
        Log.capture.info("capture started (\(String(describing: trigger), privacy: .public))")
        sessionID += 1
        phase = .capturing
        startObservingScreens()
        startCapture(screens, session: sessionID)
    }

    /// Ends a capturing or editing session without exporting (Esc, Close, screen change).
    func cancel() {
        guard phase == .capturing || phase == .editing else { return }
        Log.capture.info("session cancelled")
        endSession()
    }

    // MARK: - Capture

    private func startCapture(_ screens: [ScreenDescriptor], session: Int) {
        let provider = provider
        captureTask = Task { [weak self] in
            do {
                let displays = try await provider.captureAll(screens)
                self?.captureFinished(.success(displays), session: session)
            } catch {
                self?.captureFinished(.failure(error), session: session)
            }
        }
        let timeout = environment.timeout
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else { return }
            self?.captureFinished(.failure(CaptureError.timedOut), session: session)
        }
    }

    private func captureFinished(_ result: Result<[CapturedDisplay], any Error>, session: Int) {
        guard session == sessionID, phase == .capturing else {
            Log.capture.info("stale capture result discarded")
            return
        }
        stopCaptureTasks()
        switch result {
        case .success(let displays) where !displays.isEmpty:
            beginEditing(displays)
        case .success:
            fail(.noDisplays)
        case .failure(let error):
            fail(AppError.wrapping(error) { .captureFailed(underlying: $0) })
        }
    }

    private func beginEditing(_ displays: [CapturedDisplay]) {
        let captures = Dictionary(displays.map { ($0.screen.displayID, $0) }) { first, _ in first }
        let bounds = captures.mapValues { CGRect(origin: .zero, size: $0.screen.frame.size) }
        let initial = EditorState.initial(
            captures: captures, screens: bounds, color: preferences.annotationColor,
            lineWidth: lastLineWidth, fontSize: lastFontSize)
        state = initial
        phase = .editing
        let overlay = environment.makeOverlay()
        self.overlay = overlay
        let options = OverlayOptions(saveAt1x: preferences.saveAt1x, showShareButton: ShareExporter.isEnabled(preferences))
        overlay.show(initial, options: options) { [weak self] action in self?.send(action) }
    }

    private func stopCaptureTasks() {
        captureTask?.cancel()
        timeoutTask?.cancel()
        timeoutTask = nil
    }

    // MARK: - Session end

    /// Closes the overlays and returns to idle; drops any capture still in flight.
    func endSession() {
        sessionID += 1
        stopCaptureTasks()
        stopObservingScreens()
        closeOverlay()
        state = nil
        phase = .idle
    }

    func closeOverlay() {
        overlay?.close()
        overlay = nil
    }

    private func fail(_ error: AppError) {
        endSession()
        present(error)
    }

    /// Permission problems go to onboarding, everything else to one alert (plan §3.11).
    func present(_ error: AppError) {
        Log.capture.error("\(error.logDescription, privacy: .private)")
        if error.isPermissionProblem {
            windows.showOnboarding()
        } else {
            alerts.present(error)
        }
    }

    // MARK: - Screen configuration (E22)

    private func startObservingScreens() {
        stopObservingScreens()
        screenObserver = environment.notificationCenter.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.screenParametersChanged() }
        }
    }

    private func stopObservingScreens() {
        guard let screenObserver else { return }
        environment.notificationCenter.removeObserver(screenObserver)
        self.screenObserver = nil
    }

    private func screenParametersChanged() {
        Log.capture.info("screen parameters changed during a session")
        cancel()
    }

    /// Assigns a new editor state and remembers its width and font size for the next session,
    /// so every exit path (export, cancel, screen change) carries them over.
    func assign(_ newState: EditorState) {
        state = newState
        lastLineWidth = newState.lineWidth
        lastFontSize = newState.fontSize
    }

    func setPhase(_ newPhase: CapturePhase) {
        phase = newPhase
    }
}
