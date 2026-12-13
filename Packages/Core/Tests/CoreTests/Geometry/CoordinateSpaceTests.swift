import CoreGraphics
import Testing
@testable import Core

@Suite struct CoordinateSpaceTests {
    /// A display layout: a 2x primary, a 1x secondary left of and below it (negative origin)
    /// and a 3x display above-right.
    struct DisplayCase: Sendable, CustomTestStringConvertible {
        let name: String
        let cocoaFrame: CGRect
        let quartzFrame: CGRect
        let scale: CGFloat
        let selection: CGRect      // view-local, y-up
        let pixels: CGRect         // image pixels, y-down
        var testDescription: String { name }
    }

    static let primaryHeight: CGFloat = 900

    static let displays: [DisplayCase] = [
        DisplayCase(
            name: "primary 2x",
            cocoaFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            quartzFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            scale: 2,
            selection: CGRect(x: 10, y: 20, width: 100, height: 50),
            pixels: CGRect(x: 20, y: 1660, width: 200, height: 100)
        ),
        DisplayCase(
            name: "secondary 1x negative origin",
            cocoaFrame: CGRect(x: -1920, y: -200, width: 1920, height: 1080),
            quartzFrame: CGRect(x: -1920, y: 20, width: 1920, height: 1080),
            scale: 1,
            selection: CGRect(x: 0, y: 0, width: 1920, height: 1080),
            pixels: CGRect(x: 0, y: 0, width: 1920, height: 1080)
        ),
        DisplayCase(
            name: "third 3x above",
            cocoaFrame: CGRect(x: 1440, y: 900, width: 1000, height: 600),
            quartzFrame: CGRect(x: 1440, y: -600, width: 1000, height: 600),
            scale: 3,
            selection: CGRect(x: 100, y: 500, width: 10, height: 100),
            pixels: CGRect(x: 300, y: 0, width: 30, height: 300)
        ),
    ]

    @Test(arguments: displays)
    func cocoaQuartzAndPixelConversionsAcrossMixedScaleDisplays(_ d: DisplayCase) {
        let quartz = CoordinateSpace.quartzRect(fromCocoa: d.cocoaFrame, primaryHeight: Self.primaryHeight)
        #expect(quartz == d.quartzFrame)
        let cocoa = CoordinateSpace.cocoaRect(fromQuartz: quartz, primaryHeight: Self.primaryHeight)
        #expect(cocoa == d.cocoaFrame)
        let px = CoordinateSpace.pixelRect(for: d.selection, viewHeight: d.cocoaFrame.height, scale: d.scale)
        #expect(px == d.pixels)
    }

    @Test func pixelRectIsIntegralForFractionalInput() {
        let px = CoordinateSpace.pixelRect(
            for: CGRect(x: 0.3, y: 0.2, width: 10.4, height: 5.1), viewHeight: 100, scale: 2)
        #expect(px == CGRect(x: 1, y: 189, width: 20, height: 11))
        #expect(px == px.integral)
    }

    @Test func pixelRectStandardizesNegativeSizes() {
        let px = CoordinateSpace.pixelRect(
            for: CGRect(x: 20, y: 20, width: -10, height: -10), viewHeight: 100, scale: 1)
        #expect(px == CGRect(x: 10, y: 80, width: 10, height: 10))
    }

    @Test(arguments: [
        (CGRect(x: 0.2, y: 0.7, width: 10.1, height: 9.6), CGFloat(1), CGRect(x: 0, y: 1, width: 10, height: 9)),
        (CGRect(x: 0.2, y: 0.7, width: 10.1, height: 9.6), CGFloat(2), CGRect(x: 0, y: 0.5, width: 10.5, height: 10)),
        (CGRect(x: 1, y: 2, width: 3, height: 4), CGFloat(3), CGRect(x: 1, y: 2, width: 3, height: 4)),
    ])
    func snappedRoundsEdgesToPixelGrid(_ input: CGRect, _ scale: CGFloat, _ expected: CGRect) {
        let s = CoordinateSpace.snapped(input, scale: scale)
        #expect(abs(s.minX - expected.minX) < 1e-9)
        #expect(abs(s.minY - expected.minY) < 1e-9)
        #expect(abs(s.width - expected.width) < 1e-9)
        #expect(abs(s.height - expected.height) < 1e-9)
    }

    @Test func snappedIsIdempotentAndTranslationStable() {
        let r = CGRect(x: -3.5, y: -0.5, width: 7, height: 3)
        let once = CoordinateSpace.snapped(r, scale: 1)
        #expect(CoordinateSpace.snapped(once, scale: 1) == once)
        #expect(once.size == r.size)
    }

    @Test func snappedTreatsNonPositiveScaleAsOne() {
        let r = CGRect(x: 0.4, y: 0.6, width: 1, height: 1)
        #expect(CoordinateSpace.snapped(r, scale: 0) == CoordinateSpace.snapped(r, scale: 1))
        #expect(
            CoordinateSpace.pixelRect(for: r, viewHeight: 10, scale: -1)
                == CoordinateSpace.pixelRect(for: r, viewHeight: 10, scale: 1))
    }
}
