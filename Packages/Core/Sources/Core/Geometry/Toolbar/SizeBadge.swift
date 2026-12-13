import CoreGraphics

/// Text and placement of the selection size badge (plan §4.4 "Size badge", report §3.5).
public enum SizeBadge {
    /// Gap between the badge and the selection's top-left corner (report §3.5 `getOriginForBadge:` ±5.0).
    public static let offset: CGFloat = 5

    /// Largest value shown; guards the `Int` conversion against overflow.
    private static let maxDisplayedValue = Double(Int32.max)

    /// `"<w>x<h>"` in output pixels: `rect × scale`, or `rect × 1` when "Save at 1x" is on.
    ///
    /// Each side is rounded with `Int((v * s).rounded())`, matching `CoordinateSpace` pixel snapping.
    /// The rect is standardized first; non-finite products show as 0, huge ones as `Int32.max`.
    public static func text(for rect: CGRect, scale: CGFloat, saveAt1x: Bool) -> String {
        let factor = saveAt1x ? 1 : scale
        let size = rect.standardized.size
        return "\(pixels(size.width, factor))x\(pixels(size.height, factor))"
    }

    /// Bottom-left origin (Cocoa, y-up) of the badge.
    ///
    /// Default: 5 pt above the selection's top-left corner. When that does not fit inside `bounds`,
    /// the badge moves 5 pt inside the corner. The result is finally clamped into `bounds` (pinned to
    /// the min corner when the badge is larger than `bounds`), so it always stays on screen.
    public static func origin(selection: CGRect, badgeSize: CGSize, bounds: CGRect) -> CGPoint {
        let sel = selection.standardized
        let above = CGPoint(x: sel.minX, y: sel.maxY + offset)
        let inside = CGPoint(x: sel.minX + offset, y: sel.maxY - offset - badgeSize.height)
        let fitsAbove = bounds.contains(CGRect(origin: above, size: badgeSize))
        return CGRect(origin: fitsAbove ? above : inside, size: badgeSize).keptInside(bounds).origin
    }

    private static func pixels(_ value: CGFloat, _ factor: CGFloat) -> Int {
        let product = Double((value * factor).rounded())
        guard product.isFinite else { return 0 }
        return Int(product.clamped(to: 0...maxDisplayedValue))
    }
}
