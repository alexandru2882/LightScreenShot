import AppKit
import Core

extension RGBAColor {
    /// The colour's sRGB components; nil when it cannot be converted (pattern colours).
    init?(_ color: NSColor) {
        guard let srgb = color.usingColorSpace(.sRGB) else { return nil }
        self.init(
            red: Double(srgb.redComponent), green: Double(srgb.greenComponent),
            blue: Double(srgb.blueComponent), alpha: Double(srgb.alphaComponent))
    }
}

extension NSColor {
    convenience init(_ color: RGBAColor) {
        self.init(
            srgbRed: CGFloat(color.red), green: CGFloat(color.green),
            blue: CGFloat(color.blue), alpha: CGFloat(color.alpha))
    }
}
