import AppKit
import Core

// The passive layers of an overlay (plan §4.3 table, z order 0–2). None of them takes mouse events.

/// z 0: the frozen display image at native pixels, nearest-neighbour when magnified.
final class FrozenImageView: NSView {
    init(capture: CapturedDisplay, frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        let layer = CALayer()
        layer.contents = capture.image
        layer.contentsGravity = .resize
        layer.contentsScale = capture.scale
        layer.magnificationFilter = .nearest
        self.layer = layer
        autoresizingMask = [.width, .height]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// z 1: committed annotations plus the live draft, drawn with Core's `AnnotationRenderer` so the screen
/// matches the export.
final class AnnotationCanvasView: NSView {
    var annotations: [Annotation] = [] {
        didSet { if annotations != oldValue { needsDisplay = true } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        AnnotationRenderer.draw(annotations, in: context)
    }
}

/// z 2: black at `OVERLAY_DIM` over everything except the selection (even-odd path, report §3.4).
final class DimView: NSView {
    private let shapeLayer = CAShapeLayer()

    /// The undimmed selection on this screen, nil when the whole screen is dimmed.
    var hole: CGRect? {
        didSet { if hole != oldValue { updatePath() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        shapeLayer.fillRule = .evenOdd
        shapeLayer.fillColor = NSColor.black.withAlphaComponent(CoreConstants.OVERLAY_DIM).cgColor
        wantsLayer = true
        layer = shapeLayer
        autoresizingMask = [.width, .height]
        updatePath()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        updatePath()
    }

    private func updatePath() {
        let path = CGMutablePath()
        path.addRect(bounds)
        if let hole { path.addRect(hole) }
        shapeLayer.path = path
    }
}
