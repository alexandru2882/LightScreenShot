import CoreGraphics
import Foundation

/// The open text box of the text tool (plan §4.8, report §3.8).
///
/// The box is anchored at its top-left corner (the click point, overlay view points, y-up) and grows
/// down and right with its content. Its colour and font size are its own, so a reopened annotation keeps
/// its look; colour and size changes made while the box is open are applied to it immediately.
public struct TextDraft: Equatable, Sendable {
    /// Width of the draggable band around the box (plan §4.8).
    public static let MARGIN: CGFloat = 6
    /// Minimum box width (report §3.8).
    public static let MIN_WIDTH: CGFloat = 60
    /// Measured instead of an empty string so an empty box still has one line of height.
    private static let emptyMeasureString = " "

    public let displayID: CGDirectDisplayID
    public let topLeft: CGPoint
    public let string: String
    public let fontSize: CGFloat
    public let color: RGBAColor
    /// The committed annotation being edited (H16), or nil for a new box.
    public let original: Annotation?
    /// Id of the annotation this box commits: the original's id when reopened.
    public let id: UUID

    /// A new, empty box.
    public init(
        displayID: CGDirectDisplayID, topLeft: CGPoint, fontSize: CGFloat, color: RGBAColor, id: UUID = UUID()
    ) {
        self.init(displayID: displayID, topLeft: topLeft, string: "", fontSize: fontSize,
                  color: color, original: nil, id: id)
    }

    /// A box reopening a committed text annotation; nil when `annotation` is not text.
    public init?(reopening annotation: Annotation) {
        guard case .text(let shape) = annotation.kind else { return nil }
        let bounds = annotation.bounds
        self.init(
            displayID: annotation.displayID, topLeft: CGPoint(x: bounds.minX, y: bounds.maxY),
            string: shape.string, fontSize: shape.fontSize, color: shape.color,
            original: annotation, id: annotation.id)
    }

    private init(
        displayID: CGDirectDisplayID, topLeft: CGPoint, string: String, fontSize: CGFloat,
        color: RGBAColor, original: Annotation?, id: UUID
    ) {
        self.displayID = displayID
        self.topLeft = topLeft
        self.string = string
        self.fontSize = fontSize.clamped(to: CoreConstants.FONT_SIZE_RANGE)
        self.color = color
        self.original = original
        self.id = id
    }

    /// The box frame: text layout size (at least `MIN_WIDTH` wide, one line high), hanging from `topLeft`.
    public var frame: CGRect {
        let measured = TextShape(
            origin: .zero, string: string.isEmpty ? Self.emptyMeasureString : string,
            fontSize: fontSize, color: color)
        let size = AnnotationTextLayout.frameRect(for: measured).size
        let width = max(size.width, Self.MIN_WIDTH)
        return CGRect(x: topLeft.x, y: topLeft.y - size.height, width: width, height: size.height)
    }

    /// True on the box or within `MARGIN` around it. Clicks inside the text itself go to the text
    /// editor in the app, so any overlay click this close to the box is a drag of the box.
    public func isOnDragMargin(_ point: CGPoint) -> Bool {
        frame.insetBy(dx: -Self.MARGIN, dy: -Self.MARGIN).contains(point)
    }

    /// The `.text` annotation this box commits, with its bottom-left origin under the box.
    public var annotation: Annotation {
        let origin = CGPoint(x: topLeft.x, y: frame.minY)
        let shape = TextShape(origin: origin, string: string, fontSize: fontSize, color: color)
        return Annotation(id: id, displayID: displayID, kind: .text(shape))
    }

    // MARK: - Copies

    public func withString(_ newString: String) -> TextDraft {
        copy(string: newString)
    }

    public func moved(by delta: CGVector) -> TextDraft {
        copy(topLeft: CGPoint(x: topLeft.x + delta.dx, y: topLeft.y + delta.dy))
    }

    public func withFontSize(_ size: CGFloat) -> TextDraft {
        copy(fontSize: size)
    }

    public func withColor(_ newColor: RGBAColor) -> TextDraft {
        copy(color: newColor)
    }

    private func copy(
        topLeft: CGPoint? = nil, string: String? = nil, fontSize: CGFloat? = nil, color: RGBAColor? = nil
    ) -> TextDraft {
        TextDraft(
            displayID: displayID, topLeft: topLeft ?? self.topLeft, string: string ?? self.string,
            fontSize: fontSize ?? self.fontSize, color: color ?? self.color, original: original, id: id)
    }
}
