import AppKit
import Core

/// Copy: PNG + TIFF of the composed image, whatever the format preference (plan §4.9.5, I2).
/// No feedback on success; a failure is thrown for the coordinator's alert (plan §3.11).
struct ClipboardExporter {
    let pasteboard: any PasteboardWriting

    func copy(_ rendered: RenderedImage) async throws(AppError) -> ExportOutcome {
        let png = try await ExportRenderer.encode(rendered, format: .png)
        let tiff = try await ExportRenderer.encodeTIFF(rendered)
        do {
            try pasteboard.write(png: png, tiff: tiff)
        } catch {
            // AppError has no copy case; the closest user message is "Couldn't create the image."
            throw AppError.wrapping(error) { _ in .encodeFailed }
        }
        return .completed
    }
}

/// The pasteboard refused the item.
enum PasteboardWriteError: Error {
    case rejected
}

/// `PasteboardWriting` over an `NSPasteboard`: one item carrying `.png` and `.tiff`, after
/// `clearContents()`. Tests pass a private named pasteboard instead of `.general`.
struct SystemPasteboardWriter: PasteboardWriting {
    let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    func write(png: Data, tiff: Data) throws {
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        item.setData(tiff, forType: .tiff)
        pasteboard.clearContents()
        guard pasteboard.writeObjects([item]) else { throw PasteboardWriteError.rejected }
    }
}
