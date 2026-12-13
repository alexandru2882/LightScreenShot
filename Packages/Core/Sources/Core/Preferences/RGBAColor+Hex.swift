import Foundation

extension RGBAColor {
    private static let HEX_PREFIX: Character = "#"
    private static let HEX_DIGIT_COUNT = 8
    private static let MAX_COMPONENT: Double = 255
    private static let BITS_PER_COMPONENT = 8
    private static let COMPONENT_MASK: UInt32 = 0xFF

    /// Parses `"#RRGGBBAA"` (sRGB, case-insensitive). Returns `nil` for any other shape.
    public init?(hexRGBA text: String) {
        guard text.first == Self.HEX_PREFIX else { return nil }
        let digits = text.dropFirst()
        let isHex = digits.allSatisfy { $0.isASCII && $0.isHexDigit }
        guard digits.count == Self.HEX_DIGIT_COUNT, isHex, let value = UInt32(digits, radix: 16) else {
            return nil
        }
        let component = { (index: Int) -> Double in
            let shift = UInt32(Self.BITS_PER_COMPONENT * (3 - index))
            return Double((value >> shift) & Self.COMPONENT_MASK) / Self.MAX_COMPONENT
        }
        self.init(red: component(0), green: component(1), blue: component(2), alpha: component(3))
    }

    /// `"#RRGGBBAA"`, upper-case, each component rounded to the nearest 8-bit value.
    public var hexRGBA: String {
        let bytes = [red, green, blue, alpha].map { Int(($0 * Self.MAX_COMPONENT).rounded()) }
        return String(Self.HEX_PREFIX) + bytes.map { String(format: "%02X", $0) }.joined()
    }
}
