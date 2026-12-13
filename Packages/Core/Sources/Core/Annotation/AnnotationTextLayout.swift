import CoreGraphics
import CoreText
import Foundation

/// CoreText layout shared by `Annotation.bounds`, the renderer and the hit tester (plan §4.7, §4.8):
/// system UI font at `fontSize`, no line-fragment padding, unconstrained width (lines break only at newlines).
enum AnnotationTextLayout {
    /// Used only if the system UI font cannot be created.
    private static let fallbackFontName = "Helvetica"

    static func font(size: CGFloat) -> CTFont {
        CTFontCreateUIFontForLanguage(.system, size, nil) ?? CTFontCreateWithName(fallbackFontName as CFString, size, nil)
    }

    static func framesetter(for shape: TextShape) -> CTFramesetter {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font(size: shape.fontSize),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): AnnotationRenderer.cgColor(shape.color),
        ]
        let string = NSAttributedString(string: shape.string, attributes: attributes)
        return CTFramesetterCreateWithAttributedString(string)
    }

    /// Layout box of the text with its bottom-left corner at `shape.origin`, sizes rounded up to whole points.
    static func frameRect(for shape: TextShape) -> CGRect {
        guard !shape.string.isEmpty else { return CGRect(origin: shape.origin, size: .zero) }
        let unconstrained = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        let size = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter(for: shape), CFRange(location: 0, length: 0), nil, unconstrained, nil
        )
        return CGRect(origin: shape.origin, size: CGSize(width: ceil(size.width), height: ceil(size.height)))
    }
}
