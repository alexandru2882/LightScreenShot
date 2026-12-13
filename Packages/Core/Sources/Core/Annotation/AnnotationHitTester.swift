import CoreGraphics
import Foundation

/// Finds the topmost annotation under a point (plan §4.7; used in v1 to reopen text, H16).
/// Strokes hit when the point lies within the stroked outline widened by `tolerance` on each side;
/// filled parts (line dots, arrow head) hit inside or within `tolerance`; text hits its bounds outset by
/// `tolerance`. Rectangle and ellipse interiors do not hit.
public enum AnnotationHitTester {
    private static let miterLimit: CGFloat = 10

    /// - Parameter tolerance: extra distance in points; negative values are treated as 0.
    /// - Returns: the id of the topmost (last) hit annotation, or nil.
    public static func hit(_ point: CGPoint, in document: AnnotationDocument, tolerance: CGFloat) -> UUID? {
        let slack = max(tolerance, 0)
        return document.items.last { contains($0, point: point, tolerance: slack) }?.id
    }

    private static func contains(_ annotation: Annotation, point: CGPoint, tolerance: CGFloat) -> Bool {
        switch annotation.kind {
        case .pencil(let shape), .marker(let shape):
            return strokeContains(shape.path, width: shape.style.width + 2 * tolerance, cap: .round, point: point)
        case .line(let shape):
            let segment = AnnotationRenderer.segmentPath(from: shape.start, to: shape.end)
            return strokeContains(segment, width: shape.style.width + 2 * tolerance, cap: .butt, point: point)
                || fillContains(AnnotationRenderer.dotsPath(for: shape), tolerance: tolerance, point: point)
        case .arrow(let shape):
            return arrowContains(shape, point: point, tolerance: tolerance)
        case .rectangle(let shape):
            return strokeContains(CGPath(rect: shape.rect, transform: nil), width: shape.style.width + 2 * tolerance, cap: .butt, point: point)
        case .ellipse(let shape):
            return strokeContains(CGPath(ellipseIn: shape.rect, transform: nil), width: shape.style.width + 2 * tolerance, cap: .butt, point: point)
        case .text:
            return annotation.bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(point)
        }
    }

    private static func arrowContains(_ shape: SegmentShape, point: CGPoint, tolerance: CGFloat) -> Bool {
        let geometry = shape.arrowGeometry
        if fillContains(AnnotationRenderer.headPath(for: geometry), tolerance: tolerance, point: point) {
            return true
        }
        guard let shaft = geometry.shaft else { return false }
        let path = AnnotationRenderer.segmentPath(from: shaft.start, to: shaft.end)
        return strokeContains(path, width: shape.style.width + 2 * tolerance, cap: .butt, point: point)
    }

    private static func strokeContains(_ path: CGPath, width: CGFloat, cap: CGLineCap, point: CGPoint) -> Bool {
        path.copy(strokingWithWidth: width, lineCap: cap, lineJoin: .round, miterLimit: miterLimit).contains(point)
    }

    private static func fillContains(_ path: CGPath, tolerance: CGFloat, point: CGPoint) -> Bool {
        path.contains(point) || (tolerance > 0 && strokeContains(path, width: 2 * tolerance, cap: .round, point: point))
    }
}
