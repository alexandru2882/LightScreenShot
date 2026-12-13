import CoreGraphics
import Foundation

/// Arrow layout (report §3.8, plan §4.7): θ = direction tip→tail, head length `L = 4w + 15`,
/// wings at θ ± π/16, filled head triangle, shaft from the tail to `3w + 15` before the tip only
/// when `length² > L²`.
///
/// Deviation from the plan: `shaft` is a `Segment` instead of a `(CGPoint, CGPoint)` tuple so that
/// `Equatable` can be synthesised.
public struct ArrowGeometry: Equatable, Sendable {
    public struct Segment: Equatable, Sendable {
        public let start: CGPoint
        public let end: CGPoint

        public init(start: CGPoint, end: CGPoint) {
            self.start = start
            self.end = end
        }
    }

    public static let headLengthPerWidth: CGFloat = 4
    public static let headLengthBase: CGFloat = 15
    public static let shaftInsetPerWidth: CGFloat = 3
    public static let shaftInsetBase: CGFloat = 15
    public static let wingAngle: CGFloat = .pi / 16

    /// Tail → shaft end; nil when the arrow is not longer than its head.
    public let shaft: Segment?
    /// Filled triangle: tip, wing at θ + π/16, wing at θ − π/16.
    public let head: [CGPoint]

    public init(tail: CGPoint, tip: CGPoint, width: CGFloat) {
        let dx = tail.x - tip.x
        let dy = tail.y - tip.y
        let theta = atan2(dy, dx)
        let length = Self.headLength(width: width)
        head = [
            tip,
            Self.point(from: tip, angle: theta + Self.wingAngle, distance: length),
            Self.point(from: tip, angle: theta - Self.wingAngle, distance: length),
        ]
        let isLongerThanHead = dx * dx + dy * dy > length * length
        shaft = isLongerThanHead
            ? Segment(start: tail, end: Self.point(from: tip, angle: theta, distance: Self.shaftInset(width: width)))
            : nil
    }

    /// `L = 4w + 15`.
    public static func headLength(width: CGFloat) -> CGFloat {
        headLengthPerWidth * width + headLengthBase
    }

    /// Distance from the tip at which the shaft ends: `3w + 15`.
    public static func shaftInset(width: CGFloat) -> CGFloat {
        shaftInsetPerWidth * width + shaftInsetBase
    }

    private static func point(from origin: CGPoint, angle: CGFloat, distance: CGFloat) -> CGPoint {
        CGPoint(x: origin.x + distance * cos(angle), y: origin.y + distance * sin(angle))
    }
}
