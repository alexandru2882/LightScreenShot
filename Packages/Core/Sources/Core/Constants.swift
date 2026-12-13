import CoreGraphics

/// Session-wide constants that are not user preferences (plan §3.9).
public enum CoreConstants {
    public static let DEFAULT_LINE_WIDTH: CGFloat = 3
    public static let LINE_WIDTH_RANGE: ClosedRange<CGFloat> = 3...50
    public static let DEFAULT_FONT_SIZE: CGFloat = 24
    public static let FONT_SIZE_RANGE: ClosedRange<CGFloat> = 10...250
    public static let MARKER_ALPHA: Double = 0.3
    public static let OVERLAY_DIM: Double = 0.5
    public static let TOOLBAR_OFFSET: CGFloat = 5
    public static let MAX_UNDO_DEPTH = 100
    public static let CAPTURE_TIMEOUT: Double = 5
}

extension Comparable {
    /// Returns the value limited to `range`.
    public func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
