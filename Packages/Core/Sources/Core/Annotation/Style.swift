import CoreGraphics

/// sRGB colour with alpha, components in 0...1 (plan §4.7).
public struct RGBAColor: Equatable, Hashable, Codable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double) {
        self.red = red.clamped(to: 0...1)
        self.green = green.clamped(to: 0...1)
        self.blue = blue.clamped(to: 0...1)
        self.alpha = alpha.clamped(to: 0...1)
    }

    public static let defaultRed = RGBAColor(red: 1, green: 0, blue: 0, alpha: 1)

    public func withAlpha(_ a: Double) -> RGBAColor {
        RGBAColor(red: red, green: green, blue: blue, alpha: a)
    }
}

public struct StrokeStyle: Equatable, Sendable {
    public let color: RGBAColor
    public let width: CGFloat

    public init(color: RGBAColor, width: CGFloat) {
        self.color = color
        self.width = width
    }
}

/// Drawing tools, raw values are the original's IDs. `nil` tool = selection mode.
public enum Tool: Int, CaseIterable, Sendable {
    case pencil = 0, line, arrow, ellipse, rectangle, marker, text
}
