import AppKit
import Core

/// What the chrome layer shows on one screen.
struct SelectionChromeModel: Equatable {
    /// Selection rect in view points; nil when the selection is on another screen or absent.
    let selection: CGRect?
    /// `SizeBadge.text`, nil without a selection.
    let badgeText: String?
    /// Brush circle centre and diameter while a drawing tool is active (H12).
    let brush: BrushCircle?

    static let empty = SelectionChromeModel(selection: nil, badgeText: nil, brush: nil)
}

struct BrushCircle: Equatable {
    let center: CGPoint
    let diameter: CGFloat
}

/// z 3: selection frame, 8 handles, size badge and brush circle (plan §4.4 "Chrome", report §3.5).
final class SelectionChromeView: NSView {
    var model = SelectionChromeModel.empty {
        didSet { if model != oldValue { needsDisplay = true } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        if let rect = model.selection {
            SelectionRenderer.drawFrame(rect, in: context)
            SelectionRenderer.drawHandles(Selection(rect: rect), in: context)
            if let text = model.badgeText {
                SelectionRenderer.drawBadge(text, selection: rect, bounds: bounds)
            }
        }
        if let brush = model.brush {
            SelectionRenderer.drawBrush(brush, in: context)
        }
    }
}

/// Drawing of the selection chrome; pure Core Graphics / AppKit text, no state.
enum SelectionRenderer {
    static let LINE_WIDTH: CGFloat = 1
    static let DASH: [CGFloat] = [3, 3]
    static let BADGE_FONT_SIZE: CGFloat = 14
    static let BADGE_PADDING = CGSize(width: 5, height: 2)
    static let BADGE_CORNER_RADIUS: CGFloat = 4
    static let BADGE_BACKGROUND_ALPHA: CGFloat = 0.75

    /// 1 pt white stroke, then 1 pt black stroke dashed {3,3}, on the pixel-aligned rect edge.
    static func drawFrame(_ rect: CGRect, in context: CGContext) {
        let path = CGPath(rect: rect.insetBy(dx: LINE_WIDTH / 2, dy: LINE_WIDTH / 2), transform: nil)
        context.saveGState()
        defer { context.restoreGState() }
        context.setLineWidth(LINE_WIDTH)
        context.setStrokeColor(NSColor.white.cgColor)
        context.addPath(path)
        context.strokePath()
        context.setStrokeColor(NSColor.black.cgColor)
        context.setLineDash(phase: 0, lengths: DASH)
        context.addPath(path)
        context.strokePath()
    }

    /// 6×6 pt handles, black fill, white stroke, on corners and edge midpoints.
    static func drawHandles(_ selection: Selection, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setFillColor(NSColor.black.cgColor)
        context.setStrokeColor(NSColor.white.cgColor)
        context.setLineWidth(LINE_WIDTH)
        for rect in selection.handleRects().values {
            context.fill(rect)
            context.stroke(rect.insetBy(dx: LINE_WIDTH / 2, dy: LINE_WIDTH / 2))
        }
    }

    /// White system font on a dark rounded rect, placed by `SizeBadge.origin`.
    static func drawBadge(_ text: String, selection: CGRect, bounds: CGRect) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: BADGE_FONT_SIZE),
            .foregroundColor: NSColor.white,
        ]
        let string = NSAttributedString(string: text, attributes: attributes)
        let textSize = string.size()
        let badgeSize = CGSize(
            width: ceil(textSize.width) + 2 * BADGE_PADDING.width,
            height: ceil(textSize.height) + 2 * BADGE_PADDING.height)
        let origin = SizeBadge.origin(selection: selection, badgeSize: badgeSize, bounds: bounds)
        let badge = CGRect(origin: origin, size: badgeSize)
        NSColor.black.withAlphaComponent(BADGE_BACKGROUND_ALPHA).setFill()
        NSBezierPath(roundedRect: badge, xRadius: BADGE_CORNER_RADIUS, yRadius: BADGE_CORNER_RADIUS).fill()
        string.draw(at: CGPoint(x: badge.minX + BADGE_PADDING.width, y: badge.minY + BADGE_PADDING.height))
    }

    /// 1 pt black circle of diameter = line width around the pointer.
    static func drawBrush(_ brush: BrushCircle, in context: CGContext) {
        let radius = brush.diameter / 2
        let rect = CGRect(x: brush.center.x - radius, y: brush.center.y - radius, width: brush.diameter, height: brush.diameter)
        context.saveGState()
        defer { context.restoreGState() }
        context.setStrokeColor(NSColor.black.cgColor)
        context.setLineWidth(LINE_WIDTH)
        context.strokeEllipse(in: rect)
    }
}
