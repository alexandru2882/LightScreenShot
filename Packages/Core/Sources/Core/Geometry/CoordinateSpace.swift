import CoreGraphics

/// Conversions between Cocoa global, Quartz global, overlay view-local and image-pixel spaces (plan §4.2).
public enum CoordinateSpace {
    /// Cocoa global (y-up, primary bottom-left) -> Quartz global (y-down, primary top-left).
    public static func quartzRect(fromCocoa r: CGRect, primaryHeight h: CGFloat) -> CGRect {
        flipped(r, height: h)
    }

    /// Quartz global -> Cocoa global (the same reflection as `quartzRect(fromCocoa:primaryHeight:)`).
    public static func cocoaRect(fromQuartz r: CGRect, primaryHeight h: CGFloat) -> CGRect {
        flipped(r, height: h)
    }

    /// Selection (view points, y-up) -> image pixel rect (y-down), integral.
    /// Each edge is rounded to the nearest pixel; a non-positive scale counts as 1.
    public static func pixelRect(for sel: CGRect, viewHeight: CGFloat, scale: CGFloat) -> CGRect {
        let s = effectiveScale(scale)
        let f = flipped(sel.standardized, height: viewHeight)
        return CGRect(
            minX: roundedEdge(f.minX * s), minY: roundedEdge(f.minY * s),
            maxX: roundedEdge(f.maxX * s), maxY: roundedEdge(f.maxY * s))
    }

    /// Snap to the screen's pixel grid; replaces backingAlignedRect (report §3.5).
    /// Each edge moves to the nearest pixel boundary (ties up), so snapping is idempotent and a
    /// translated rect keeps its snapped size. A non-positive scale counts as 1.
    public static func snapped(_ r: CGRect, scale: CGFloat) -> CGRect {
        let s = effectiveScale(scale)
        let n = r.standardized
        return CGRect(
            minX: roundedEdge(n.minX * s) / s, minY: roundedEdge(n.minY * s) / s,
            maxX: roundedEdge(n.maxX * s) / s, maxY: roundedEdge(n.maxY * s) / s)
    }

    private static let HALF: CGFloat = 0.5

    private static func flipped(_ r: CGRect, height: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: height - r.maxY, width: r.width, height: r.height)
    }

    private static func effectiveScale(_ scale: CGFloat) -> CGFloat {
        scale > 0 ? scale : 1
    }

    /// Rounds half up (floor(v + 0.5)), consistent for negative coordinates.
    private static func roundedEdge(_ v: CGFloat) -> CGFloat {
        (v + HALF).rounded(.down)
    }
}
