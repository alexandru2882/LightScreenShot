import CoreGraphics
import CoreText
import Foundation

/// Core Graphics drawing of annotations, shared by the overlay and the export (plan §4.7, report §3.8).
/// Draws into the caller's context in its current (y-up) coordinate space; the context's graphics state
/// is restored after each annotation. Colours are sRGB.
public enum AnnotationRenderer {
    /// Draws `annotations` bottom to top.
    public static func draw(_ annotations: [Annotation], in context: CGContext) {
        annotations.forEach { draw($0, in: context) }
    }

    public static func draw(_ annotation: Annotation, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        switch annotation.kind {
        case .pencil(let shape), .marker(let shape):
            drawFreehand(shape, in: context)
        case .line(let shape):
            drawLine(shape, in: context)
        case .arrow(let shape):
            drawArrow(shape, in: context)
        case .rectangle(let shape):
            stroke(CGPath(rect: shape.rect, transform: nil), style: shape.style, in: context)
        case .ellipse(let shape):
            stroke(CGPath(ellipseIn: shape.rect, transform: nil), style: shape.style, in: context)
        case .text(let shape):
            drawText(shape, in: context)
        }
    }

    /// The colour as an sRGB `CGColor`.
    static func cgColor(_ color: RGBAColor) -> CGColor {
        CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
    }

    /// One path, round caps and joins, stroked once: a translucent marker does not darken where it overlaps itself.
    private static func drawFreehand(_ shape: FreehandShape, in context: CGContext) {
        context.setLineCap(.round)
        context.setLineJoin(.round)
        stroke(shape.path, style: shape.style, in: context)
    }

    /// Stroke plus filled dots of radius `0.45·w` at both ends.
    private static func drawLine(_ shape: SegmentShape, in context: CGContext) {
        stroke(segmentPath(from: shape.start, to: shape.end), style: shape.style, in: context)
        context.setFillColor(cgColor(shape.style.color))
        fill(dotsPath(for: shape), in: context)
    }

    /// Optional shaft stroked, head triangle filled.
    private static func drawArrow(_ shape: SegmentShape, in context: CGContext) {
        let geometry = shape.arrowGeometry
        if let shaft = geometry.shaft {
            stroke(segmentPath(from: shaft.start, to: shaft.end), style: shape.style, in: context)
        }
        context.setFillColor(cgColor(shape.style.color))
        fill(headPath(for: geometry), in: context)
    }

    private static func drawText(_ shape: TextShape, in context: CGContext) {
        let rect = AnnotationTextLayout.frameRect(for: shape)
        guard !rect.isEmpty else { return }
        let frame = CTFramesetterCreateFrame(
            AnnotationTextLayout.framesetter(for: shape), CFRange(location: 0, length: 0),
            CGPath(rect: rect, transform: nil), nil
        )
        context.textMatrix = .identity
        CTFrameDraw(frame, context)
    }

    private static func stroke(_ path: CGPath, style: StrokeStyle, in context: CGContext) {
        context.setStrokeColor(cgColor(style.color))
        context.setLineWidth(style.width)
        context.addPath(path)
        context.strokePath()
    }

    private static func fill(_ path: CGPath, in context: CGContext) {
        context.addPath(path)
        context.fillPath()
    }

    // MARK: Paths shared with the hit tester

    static func segmentPath(from start: CGPoint, to end: CGPoint) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: [start, end])
        return path
    }

    static func dotsPath(for shape: SegmentShape) -> CGPath {
        let radius = shape.endDotRadius
        let path = CGMutablePath()
        [shape.start, shape.end].forEach { center in
            path.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
        }
        return path
    }

    static func headPath(for geometry: ArrowGeometry) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: geometry.head)
        path.closeSubpath()
        return path
    }
}
