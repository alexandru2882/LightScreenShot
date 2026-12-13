import CoreGraphics

/// Selection chrome and gesture metrics (plan §4.4, report §3.5).
public enum SelectionMetrics {
    /// Handle square side, in points.
    public static let HANDLE_SIDE: CGFloat = 6
    /// Extra hit area around each handle, in points (new).
    public static let HIT_TOLERANCE: CGFloat = 4
    /// A freshly created selection narrower or shorter than this (points) is discarded (new).
    public static let MIN_SELECTION_SIDE: CGFloat = 2
}

/// The 8 resize handles on corners and edge midpoints, in Cocoa (y-up) terms.
public enum Handle: CaseIterable, Sendable {
    case bottomLeft, bottom, bottomRight, right, topRight, top, topLeft, left

    /// True for the four corner handles.
    public var isCorner: Bool {
        switch self {
        case .bottomLeft, .bottomRight, .topRight, .topLeft: true
        case .bottom, .right, .top, .left: false
        }
    }
}

public enum SelectionHit: Equatable, Sendable {
    case handle(Handle), inside, outside
}

/// A selection rectangle in overlay view points (y-up). The reducer keeps it snapped.
public struct Selection: Equatable, Sendable {
    public let rect: CGRect

    public init(rect: CGRect) {
        self.rect = rect.standardized
    }

    /// Handle squares of `side` points centred on the corners and edge midpoints.
    public func handleRects(side: CGFloat = SelectionMetrics.HANDLE_SIDE) -> [Handle: CGRect] {
        Dictionary(uniqueKeysWithValues: Handle.allCases.map { ($0, handleRect($0, side: side)) })
    }

    /// Handle (corners win over edges when they overlap), then inside, then outside.
    /// Each handle's hit area is its square grown by `tolerance` on every side.
    public func hitTest(_ p: CGPoint, tolerance: CGFloat = SelectionMetrics.HIT_TOLERANCE) -> SelectionHit {
        let ordered = Handle.allCases.filter(\.isCorner) + Handle.allCases.filter { !$0.isCorner }
        let hit = ordered.first {
            handleRect($0, side: SelectionMetrics.HANDLE_SIDE)
                .insetBy(dx: -tolerance, dy: -tolerance)
                .contains(p)
        }
        if let hit { return .handle(hit) }
        return rect.contains(p) ? .inside : .outside
    }

    /// Translated by `d`, then moved back inside `bounds` with its size unchanged.
    public func moved(by d: CGVector, within bounds: CGRect) -> Selection {
        Selection(rect: rect.offsetBy(dx: d.dx, dy: d.dy).keptInside(bounds))
    }

    /// The edges owned by `h` follow `p` (clamped to `bounds`); the opposite edges stay fixed.
    /// Dragging past the opposite edge normalises the rect.
    public func resized(_ h: Handle, to p: CGPoint, within bounds: CGRect) -> Selection {
        let q = p.clamped(to: bounds)
        let edges = Self.movingEdges(h)
        let minX = edges.horizontal == .min ? q.x : rect.minX
        let maxX = edges.horizontal == .max ? q.x : rect.maxX
        let minY = edges.vertical == .min ? q.y : rect.minY
        let maxY = edges.vertical == .max ? q.y : rect.maxY
        return Selection(rect: CGRect(minX: minX, minY: minY, maxX: maxX, maxY: maxY))
    }

    // MARK: - Private

    private enum Edge { case min, max, none }

    private static func movingEdges(_ h: Handle) -> (horizontal: Edge, vertical: Edge) {
        switch h {
        case .bottomLeft: (.min, .min)
        case .bottom: (.none, .min)
        case .bottomRight: (.max, .min)
        case .right: (.max, .none)
        case .topRight: (.max, .max)
        case .top: (.none, .max)
        case .topLeft: (.min, .max)
        case .left: (.min, .none)
        }
    }

    private func anchor(_ h: Handle) -> CGPoint {
        let edges = Self.movingEdges(h)
        return CGPoint(x: coordinate(edges.horizontal, rect.minX, rect.midX, rect.maxX),
                       y: coordinate(edges.vertical, rect.minY, rect.midY, rect.maxY))
    }

    private func coordinate(_ e: Edge, _ low: CGFloat, _ mid: CGFloat, _ high: CGFloat) -> CGFloat {
        switch e {
        case .min: low
        case .none: mid
        case .max: high
        }
    }

    private func handleRect(_ h: Handle, side: CGFloat) -> CGRect {
        let c = anchor(h)
        return CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side)
    }
}
