import Core
import Foundation

/// Shows the system share picker for a file (real: `SystemSharePicker`).
/// Returns true when the user chose a service, false when the picker was dismissed.
protocol SharePickerPresenting {
    func share(_ fileURL: URL, anchor: CGRect) async -> Bool
}

/// Optional Share (plan §4.9.8, G15): encode in the preferred format, write to the app's
/// temporary folder under the default name (the OS purges it, D8), then the share picker.
struct ShareExporter {
    let picker: any SharePickerPresenting
    let naming: ExportNaming
    /// The app's temporary folder in production.
    let directory: URL

    /// Whether Share is offered: the preference, unless compiled out with `-D NO_SHARE` (§10 #3).
    /// The overlay uses this to hide the button; `ExportService` refuses `.share` when false.
    static func isEnabled(_ preferences: PreferencesStore) -> Bool {
        #if NO_SHARE
        return false
        #else
        return preferences.showShareButton
        #endif
    }

    func share(_ rendered: RenderedImage, format: ImageFormat, anchor: CGRect) async throws(AppError) -> ExportOutcome {
        let url = directory.appendingPathComponent(naming.defaultName(for: format), isDirectory: false)
        let data = try await ExportRenderer.encode(rendered, format: format)
        try ExportFileWriter.write(data, to: url)
        let didChoose = await picker.share(url, anchor: anchor)
        return didChoose ? .completed : .cancelled
    }
}
