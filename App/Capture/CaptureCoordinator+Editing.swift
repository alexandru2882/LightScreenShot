import Core
import CoreGraphics

/// Editing and export (plan §3.5 steps 5–8, §4.9.1).
extension CaptureCoordinator {
    /// Runs one user input through `EditorReducer`, renders the result and performs its effect.
    func send(_ action: EditorAction) {
        guard phase == .editing, let current = state else { return }
        let transition = EditorReducer.reduce(current, action)
        assign(transition.state)
        if case .setColor(let color) = action {
            preferences.annotationColor = color   // broadcast and persisted (G18)
        }
        overlay?.update(transition.state)
        perform(transition.effect, state: transition.state)
    }

    private func perform(_ effect: EditorEffect?, state: EditorState) {
        switch effect {
        case nil:
            return
        case .beep:
            environment.beep()
        case .cancelSession:
            cancel()
        case .export(let kind):
            export(kind, from: state)
        }
    }

    /// Order (plan §4.9.1): the reducer has already committed open text and deselected the tool;
    /// build the request, capture the share anchor, close the overlays, then run the action.
    private func export(_ kind: ExportKind, from state: EditorState) {
        guard let request = ExportRequestBuilder.request(from: state, outputScale: preferences.outputScale) else {
            environment.beep()
            return
        }
        let action = exportAction(kind, request: request)
        endSession()
        setPhase(.exporting)
        let needsModal = kind != .copy
        if needsModal { environment.activation.activateForModal() }
        Task { [weak self] in
            await self?.runExport(action, request: request, restoresFocus: needsModal)
        }
    }

    private func exportAction(_ kind: ExportKind, request: ExportRequest) -> ExportAction {
        switch kind {
        case .copy: .copy
        case .save: .save
        case .print: .print
        case .share: .share(anchor: overlay?.shareAnchor ?? ExportRequestBuilder.globalSelectionRect(of: request))
        }
    }

    private func runExport(_ action: ExportAction, request: ExportRequest, restoresFocus: Bool) async {
        let result: Result<ExportOutcome, AppError>
        do {
            let outcome = try await exporter.perform(action, request: request)
            Log.export.info("export \(String(describing: action), privacy: .public) \(String(describing: outcome), privacy: .public)")
            result = .success(outcome)
        } catch {
            result = .failure(error)
        }
        setPhase(.idle)
        if case .failure(let failure) = result { present(failure) }
        if restoresFocus && !Self.chosenServiceOwnsFocus(action, result) {
            environment.activation.restorePreviousApp()
        }
    }

    /// A chosen share service (AirDrop, Messages, Mail…) presents its own UI in this process after
    /// the picker returns; re-activating the previous app would bury it.
    private static func chosenServiceOwnsFocus(_ action: ExportAction, _ result: Result<ExportOutcome, AppError>) -> Bool {
        guard case .share = action, case .success(.completed) = result else { return false }
        return true
    }
}
