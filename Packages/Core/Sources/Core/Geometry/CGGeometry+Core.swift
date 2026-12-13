import CoreGraphics

extension CGRect {
    /// The standardized rect spanned by two points, in any drag direction.
    public init(spanning a: CGPoint, _ b: CGPoint) {
        self.init(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
    }

    /// The rect with the given edges (`minX`…`maxX`, `minY`…`maxY`), normalised if they are swapped.
    public init(minX: CGFloat, minY: CGFloat, maxX: CGFloat, maxY: CGFloat) {
        self.init(spanning: CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: maxY))
    }

    /// The rect translated as little as possible to lie inside `bounds`.
    /// A rect larger than `bounds` on an axis is pinned to the bounds' minimum on that axis.
    public func keptInside(_ bounds: CGRect) -> CGRect {
        let r = standardized
        let b = bounds.standardized
        let x = max(b.minX, min(r.minX, b.maxX - r.width))
        let y = max(b.minY, min(r.minY, b.maxY - r.height))
        return CGRect(x: x, y: y, width: r.width, height: r.height)
    }
}

extension CGPoint {
    /// The point limited to `bounds` (edges inclusive).
    public func clamped(to bounds: CGRect) -> CGPoint {
        let b = bounds.standardized
        return CGPoint(x: x.clamped(to: b.minX...b.maxX), y: y.clamped(to: b.minY...b.maxY))
    }

    /// Vector from `origin` to this point.
    public func offset(from origin: CGPoint) -> CGVector {
        CGVector(dx: x - origin.x, dy: y - origin.y)
    }
}
