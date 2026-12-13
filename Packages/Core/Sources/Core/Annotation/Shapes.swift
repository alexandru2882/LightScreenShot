import CoreGraphics

/// Freehand stroke used by the pencil and the marker (plan §4.7). Coordinates are overlay-view points.
public struct FreehandShape: Equatable, Sendable {
    public let points: [CGPoint]
    public let style: StrokeStyle

    public init(points: [CGPoint], style: StrokeStyle) {
        self.points = points
        self.style = style
    }

    /// One path through all points. A single point becomes a zero-length segment, so a round cap
    /// renders (and hit-tests) it as a dot. Empty when there are no points.
    public var path: CGPath {
        let path = CGMutablePath()
        guard let first = points.first else { return path }
        path.move(to: first)
        path.addLines(between: points.count == 1 ? [first, first] : points)
        return path
    }
}

/// Two-point shape used by the line and the arrow. For the arrow, `start` is the tail and `end` the tip.
public struct SegmentShape: Equatable, Sendable {
    /// Line end dots have radius `0.45·w` (report §3.8).
    public static let endDotRadiusFactor: CGFloat = 0.45

    public let start: CGPoint
    public let end: CGPoint
    public let style: StrokeStyle

    public init(start: CGPoint, end: CGPoint, style: StrokeStyle) {
        self.start = start
        self.end = end
        self.style = style
    }

    /// Radius of the filled dots drawn at both ends of a line.
    public var endDotRadius: CGFloat { style.width * Self.endDotRadiusFactor }

    /// Arrow geometry with `start` as the tail and `end` as the tip.
    public var arrowGeometry: ArrowGeometry {
        ArrowGeometry(tail: start, tip: end, width: style.width)
    }
}

/// Rectangle or ellipse. `rect` is always normalised (non-negative width and height).
public struct BoxShape: Equatable, Sendable {
    public let rect: CGRect
    public let style: StrokeStyle

    public init(rect: CGRect, style: StrokeStyle) {
        self.rect = rect.standardized
        self.style = style
    }

    /// The box spanned by two drag points, in any drag direction.
    public init(from start: CGPoint, to end: CGPoint, style: StrokeStyle) {
        self.init(rect: CGRect(x: start.x, y: start.y, width: end.x - start.x, height: end.y - start.y), style: style)
    }
}

/// Committed text. `origin` is the bottom-left corner of the text's layout box in y-up view coordinates.
public struct TextShape: Equatable, Sendable {
    public let origin: CGPoint
    public let string: String
    public let fontSize: CGFloat
    public let color: RGBAColor

    public init(origin: CGPoint, string: String, fontSize: CGFloat, color: RGBAColor) {
        self.origin = origin
        self.string = string
        self.fontSize = fontSize
        self.color = color
    }
}

public enum AnnotationKind: Equatable, Sendable {
    case pencil(FreehandShape)
    case marker(FreehandShape)
    case line(SegmentShape)
    case arrow(SegmentShape)
    case rectangle(BoxShape)
    case ellipse(BoxShape)
    case text(TextShape)
}
