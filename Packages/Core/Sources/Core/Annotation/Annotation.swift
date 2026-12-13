import CoreGraphics
import Foundation

/// One vector annotation on the screen `displayID` (plan §4.7). Coordinates are overlay-view points, y-up.
public struct Annotation: Equatable, Identifiable, Sendable {
    public let id: UUID
    public let displayID: CGDirectDisplayID
    public let kind: AnnotationKind

    public init(id: UUID, displayID: CGDirectDisplayID, kind: AnnotationKind) {
        self.id = id
        self.displayID = displayID
        self.kind = kind
    }

    /// Area the annotation can paint: geometry outset by half the stroke width, the arrow head included,
    /// text measured with CoreText. `CGRect.null` for a freehand shape without points.
    public var bounds: CGRect {
        switch kind {
        case .pencil(let shape), .marker(let shape):
            return Self.outset(Self.boundingRect(of: shape.points), by: shape.style.width)
        case .line(let shape):
            return Self.outset(Self.boundingRect(of: [shape.start, shape.end]), by: shape.style.width)
        case .arrow(let shape):
            let geometry = shape.arrowGeometry
            let shaftPoints = geometry.shaft.map { [$0.start, $0.end] } ?? []
            return Self.outset(Self.boundingRect(of: geometry.head + shaftPoints), by: shape.style.width)
        case .rectangle(let shape), .ellipse(let shape):
            return Self.outset(shape.rect, by: shape.style.width)
        case .text(let shape):
            return AnnotationTextLayout.frameRect(for: shape)
        }
    }

    private static func boundingRect(of points: [CGPoint]) -> CGRect {
        guard let first = points.first else { return .null }
        return points.dropFirst().reduce(CGRect(origin: first, size: .zero)) { rect, point in
            rect.union(CGRect(origin: point, size: .zero))
        }
    }

    private static func outset(_ rect: CGRect, by strokeWidth: CGFloat) -> CGRect {
        rect.isNull ? rect : rect.insetBy(dx: -strokeWidth / 2, dy: -strokeWidth / 2)
    }
}

// MARK: - Drafts (plan §4.7)

extension Annotation {
    /// Shapes whose largest dimension is below this are discarded on mouse-up.
    public static let minimumShapeDimension: CGFloat = 1
    /// Freehand strokes need at least this many points to be committed.
    public static let minimumFreehandPoints = 2

    /// Builds the live draft for a drag (or the text annotation for a text commit).
    /// - pencil/marker: all `points`; the marker colour gets alpha `CoreConstants.MARKER_ALPHA`.
    /// - line/arrow: first point → last point (arrow tail → tip).
    /// - rectangle/ellipse: the normalised box spanned by the first and last point.
    /// - text: `text` at the first point, `style.color`, `fontSize` clamped to `CoreConstants.FONT_SIZE_RANGE`.
    /// - Returns: nil when `points` is empty.
    public static func draft(
        tool: Tool,
        points: [CGPoint],
        style: StrokeStyle,
        fontSize: CGFloat,
        displayID: CGDirectDisplayID,
        text: String = "",
        id: UUID = UUID()
    ) -> Annotation? {
        guard let first = points.first, let last = points.last else { return nil }
        let kind: AnnotationKind = switch tool {
        case .pencil:
            .pencil(FreehandShape(points: points, style: style))
        case .marker:
            .marker(FreehandShape(
                points: points,
                style: StrokeStyle(color: style.color.withAlpha(CoreConstants.MARKER_ALPHA), width: style.width)
            ))
        case .line:
            .line(SegmentShape(start: first, end: last, style: style))
        case .arrow:
            .arrow(SegmentShape(start: first, end: last, style: style))
        case .rectangle:
            .rectangle(BoxShape(from: first, to: last, style: style))
        case .ellipse:
            .ellipse(BoxShape(from: first, to: last, style: style))
        case .text:
            .text(TextShape(
                origin: first, string: text,
                fontSize: fontSize.clamped(to: CoreConstants.FONT_SIZE_RANGE), color: style.color
            ))
        }
        return Annotation(id: id, displayID: displayID, kind: kind)
    }

    /// Discard rules (new, plan §4.7): freehand needs ≥ 2 points, shapes need a largest dimension ≥ 1 pt,
    /// text must contain a non-whitespace character.
    public var isCommittable: Bool {
        switch kind {
        case .pencil(let shape), .marker(let shape):
            return shape.points.count >= Self.minimumFreehandPoints
        case .line(let shape), .arrow(let shape):
            return Self.isLargeEnough(width: abs(shape.end.x - shape.start.x), height: abs(shape.end.y - shape.start.y))
        case .rectangle(let shape), .ellipse(let shape):
            return Self.isLargeEnough(width: shape.rect.width, height: shape.rect.height)
        case .text(let shape):
            return !shape.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private static func isLargeEnough(width: CGFloat, height: CGFloat) -> Bool {
        max(width, height) >= minimumShapeDimension
    }
}
