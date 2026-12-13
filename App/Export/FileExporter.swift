import Core
import Foundation

/// Where and how the user chose to save.
struct SaveDestination: Equatable {
    let url: URL
    /// Format picked in the panel's accessory (defaults to the preference).
    let kind: StoredImageFormat
}

/// Asks the user for a save location (real: `SystemSavePanel`). Returns nil when cancelled.
protocol SavePanelPresenting {
    func chooseDestination(suggestedName: String, kind: StoredImageFormat) async -> SaveDestination?
}

/// Save: `NSSavePanel` with the default name, encode in the chosen format, atomic write
/// (plan §4.9.6, I3, I4). A cancelled panel is `.cancelled`; a write error is `.writeFailed`.
struct FileExporter {
    let panel: any SavePanelPresenting
    let naming: ExportNaming
    let preferences: PreferencesStore

    func save(_ rendered: RenderedImage) async throws(AppError) -> ExportOutcome {
        let kind = preferences.imageFormat
        let format = kind.imageFormat(jpegQuality: preferences.jpegQuality)
        let name = naming.defaultName(for: format)
        guard let destination = await panel.chooseDestination(suggestedName: name, kind: kind) else {
            return .cancelled
        }
        let chosen = destination.kind.imageFormat(jpegQuality: preferences.jpegQuality)
        let data = try await ExportRenderer.encode(rendered, format: chosen)
        try ExportFileWriter.write(data, to: destination.url)
        Log.export.info("saved \(destination.url.path, privacy: .private)")
        return .completed
    }
}
