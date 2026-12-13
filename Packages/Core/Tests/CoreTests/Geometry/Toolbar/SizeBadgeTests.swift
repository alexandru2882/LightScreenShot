import CoreGraphics
import Testing
@testable import Core

@Suite struct SizeBadgeTests {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let badge = CGSize(width: 80, height: 22)

    @Test func showsPixelsAtNativeScale() {
        let rect = CGRect(x: 10, y: 20, width: 200.5, height: 100)
        #expect(SizeBadge.text(for: rect, scale: 2, saveAt1x: false) == "401x200")
        #expect(SizeBadge.text(for: rect, scale: 1, saveAt1x: false) == "201x100")
    }

    @Test func showsPointsWhenSaveAt1x() {
        let rect = CGRect(x: 10, y: 20, width: 200, height: 100)
        #expect(SizeBadge.text(for: rect, scale: 2, saveAt1x: true) == "200x100")
    }

    @Test func roundsScaledValuesToNearestPixel() {
        // 1.5x scaled mode: 333 * 1.5 = 499.5 -> 500 (schoolbook rounding, as CoordinateSpace snapping).
        let rect = CGRect(x: 0, y: 0, width: 333, height: 111)
        #expect(SizeBadge.text(for: rect, scale: 1.5, saveAt1x: false) == "500x167")
    }

    @Test func usesStandardizedSizeForNegativeRects() {
        let rect = CGRect(x: 100, y: 100, width: -40, height: -30)
        #expect(SizeBadge.text(for: rect, scale: 2, saveAt1x: false) == "80x60")
    }

    @Test func nonFiniteOrHugeValuesDoNotTrap() {
        let infinite = CGRect(x: 0, y: 0, width: 1e300, height: 10)
        #expect(SizeBadge.text(for: infinite, scale: 2, saveAt1x: false) == "\(Int32.max)x20")
        #expect(SizeBadge.text(for: CGRect(x: 0, y: 0, width: 10, height: 10), scale: .nan, saveAt1x: false) == "0x0")
    }

    @Test func badgeSitsFivePointsAboveTopLeftCorner() {
        let sel = CGRect(x: 100, y: 200, width: 300, height: 150)
        #expect(SizeBadge.origin(selection: sel, badgeSize: badge, bounds: screen) == CGPoint(x: 100, y: 355))
    }

    @Test func badgeOriginStaysOnScreen() {
        // Top edge: moved 5 pt inside the corner.
        let top = CGRect(x: 100, y: 500, width: 300, height: 400)
        #expect(SizeBadge.origin(selection: top, badgeSize: badge, bounds: screen) == CGPoint(x: 105, y: 873))
        // Full screen.
        #expect(SizeBadge.origin(selection: screen, badgeSize: badge, bounds: screen) == CGPoint(x: 5, y: 873))
        // Narrow selection at the right edge: inside the corner, then x clamped to the screen.
        let right = CGRect(x: 1430, y: 200, width: 10, height: 10)
        #expect(SizeBadge.origin(selection: right, badgeSize: badge, bounds: screen) == CGPoint(x: 1360, y: 183))
        // Negative-origin secondary screen, selection touching its top.
        let left = CGRect(x: -1080, y: -500, width: 1080, height: 1920)
        let sel = CGRect(x: -1080, y: 1000, width: 200, height: 420)
        let origin = SizeBadge.origin(selection: sel, badgeSize: badge, bounds: left)
        #expect(origin == CGPoint(x: -1075, y: 1393))
        #expect(left.contains(CGRect(origin: origin, size: badge)))
    }

    @Test func badgeLargerThanScreenPinsToMinCorner() {
        let tiny = CGRect(x: 0, y: 0, width: 50, height: 10)
        let sel = CGRect(x: 0, y: 0, width: 50, height: 10)
        #expect(SizeBadge.origin(selection: sel, badgeSize: badge, bounds: tiny) == CGPoint(x: 0, y: 0))
    }
}
