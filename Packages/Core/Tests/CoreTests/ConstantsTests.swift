import CoreGraphics
import Testing
@testable import Core

@Suite struct ConstantsTests {
    @Test func clampedLimitsToRange() {
        #expect(CGFloat(1).clamped(to: 3...50) == 3)
        #expect(CGFloat(60).clamped(to: 3...50) == 50)
        #expect(CGFloat(10).clamped(to: 3...50) == 10)
    }

    @Test func rgbaColorClampsComponents() {
        let c = RGBAColor(red: 2, green: -1, blue: 0.5, alpha: 1.5)
        #expect(c == RGBAColor(red: 1, green: 0, blue: 0.5, alpha: 1))
        #expect(RGBAColor.defaultRed.withAlpha(0.3).alpha == 0.3)
    }

    @Test func toolRawValuesMatchOriginalIDs() {
        #expect(Tool.pencil.rawValue == 0)
        #expect(Tool.text.rawValue == 6)
    }
}
