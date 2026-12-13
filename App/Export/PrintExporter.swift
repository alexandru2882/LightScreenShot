import AppKit

/// Runs a print operation; returns false when the user cancelled (real: `ModalPrintRunner`).
protocol PrintOperationRunning {
    func run(_ operation: NSPrintOperation) -> Bool
}

/// Shows the print panel modally after activating the app (plan §4.9.7, D4).
struct ModalPrintRunner: PrintOperationRunning {
    func run(_ operation: NSPrintOperation) -> Bool {
        NSApp.activate()
        return operation.run()
    }
}

/// Print: the image at point size in an `NSImageView`, a copy of the shared print info with fit
/// pagination and centring, and the print panel (plan §4.9.7, I5). Needs the `print` entitlement.
struct PrintExporter {
    let runner: any PrintOperationRunning

    func print(_ rendered: RenderedImage) -> ExportOutcome {
        let operation = Self.makeOperation(for: rendered, printInfo: Self.makePrintInfo(from: .shared))
        let isConfirmed = runner.run(operation)
        Log.export.info("print \(isConfirmed ? "confirmed" : "cancelled", privacy: .public)")
        return isConfirmed ? .completed : .cancelled
    }

    /// A copy of `base` that fits the image on one page, centred. `base` is left untouched.
    static func makePrintInfo(from base: NSPrintInfo) -> NSPrintInfo {
        let info = (base.copy() as? NSPrintInfo) ?? NSPrintInfo()
        info.horizontalPagination = .fit
        info.verticalPagination = .fit
        info.isHorizontallyCentered = true
        info.isVerticallyCentered = true
        return info
    }

    static func makeOperation(for rendered: RenderedImage, printInfo: NSPrintInfo) -> NSPrintOperation {
        let size = rendered.pointSize
        let view = NSImageView(frame: NSRect(origin: .zero, size: size))
        view.image = NSImage(cgImage: rendered.image, size: size)
        view.imageScaling = .scaleProportionallyUpOrDown
        let operation = NSPrintOperation(view: view, printInfo: printInfo)
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        return operation
    }
}
