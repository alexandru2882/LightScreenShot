import AppKit
import Core

/// The Export seam (`ExportActionPerforming`, plan §4.9): flattens the request once, then copies,
/// saves, prints or shares. Format and share visibility come from `PreferencesStore`; the output
/// scale comes from the request. Holds no session state, so every call starts from idle.
struct ExportService: ExportActionPerforming {
    private let preferences: PreferencesStore
    private let clipboard: ClipboardExporter
    private let file: FileExporter
    private let printer: PrintExporter
    private let sharer: ShareExporter

    /// Production initializer for `AppEnvironment.live` (SEAMS.md: preferences, clock, pasteboard writer).
    init(preferences: PreferencesStore, clock: any Core.Clock, pasteboard: any PasteboardWriting) {
        self.init(preferences: preferences, pasteboard: pasteboard, naming: ExportNaming(clock: clock))
    }

    /// Full initializer; tests replace the panels and the share folder.
    init(
        preferences: PreferencesStore,
        pasteboard: any PasteboardWriting,
        naming: ExportNaming,
        savePanel: any SavePanelPresenting = SystemSavePanel(),
        printRunner: any PrintOperationRunning = ModalPrintRunner(),
        sharePicker: any SharePickerPresenting = SystemSharePicker(),
        shareDirectory: URL = FileManager.default.temporaryDirectory
    ) {
        self.preferences = preferences
        clipboard = ClipboardExporter(pasteboard: pasteboard)
        file = FileExporter(panel: savePanel, naming: naming, preferences: preferences)
        printer = PrintExporter(runner: printRunner)
        sharer = ShareExporter(picker: sharePicker, naming: naming, directory: shareDirectory)
    }

    func perform(_ action: ExportAction, request: ExportRequest) async throws(AppError) -> ExportOutcome {
        Log.export.info("export \(String(describing: action), privacy: .public)")
        if case .share = action, !ShareExporter.isEnabled(preferences) {
            Log.export.info("share is disabled; nothing exported")
            return .cancelled
        }
        do {
            let rendered = try await ExportRenderer.render(request)
            return try await run(action, rendered)
        } catch {
            Log.export.error("\(error.logDescription, privacy: .private)")
            throw error
        }
    }

    private func run(_ action: ExportAction, _ rendered: RenderedImage) async throws(AppError) -> ExportOutcome {
        switch action {
        case .copy:
            try await clipboard.copy(rendered)
        case .save:
            try await file.save(rendered)
        case .print:
            printer.print(rendered)
        case .share(let anchor):
            try await sharer.share(rendered, format: preferences.exportFormat, anchor: anchor)
        }
    }
}
