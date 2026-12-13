import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Core

/// Golden-image tests (plan M4): each tool rendered on a white 200×200 sRGB RGBA bitmap and compared
/// with `Golden/<tool>.png`. Run with `RECORD_GOLDEN=1` to (re)write the PNGs into the source tree.
@Suite struct AnnotationGoldenTests {
    /// Per-channel tolerance for anti-aliasing differences between OS releases.
    private static let channelTolerance = 12
    /// Fraction of pixels allowed to exceed `channelTolerance`.
    private static let maxMismatchFraction = 0.002
    /// CoreText output varies across OS versions: text compares its ink bounding box, within this many pixels.
    private static let textInkTolerance: CGFloat = 4

    private static let blue = RGBAColor(red: 0, green: 0.3, blue: 1, alpha: 1)

    private static func sample(_ tool: Tool) -> Annotation? {
        let style = StrokeStyle(color: tool == .marker ? blue : .defaultRed, width: tool == .marker ? 16 : 5)
        let points: [CGPoint] = switch tool {
        case .pencil, .marker:
            [CGPoint(x: 20, y: 30), CGPoint(x: 60, y: 170), CGPoint(x: 100, y: 40), CGPoint(x: 140, y: 160), CGPoint(x: 180, y: 50)]
        case .line, .arrow:
            [CGPoint(x: 30, y: 40), CGPoint(x: 170, y: 160)]
        case .ellipse, .rectangle:
            [CGPoint(x: 170, y: 160), CGPoint(x: 30, y: 40)]
        case .text:
            [CGPoint(x: 20, y: 80)]
        }
        return Annotation.draft(tool: tool, points: points, style: style, fontSize: 32, displayID: 1, text: "Ab 12\nXy")
    }

    private static var sourceGoldenDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Golden", isDirectory: true)
    }

    @Test(arguments: Tool.allCases)
    func renderMatchesGolden(tool: Tool) throws {
        let annotation = try #require(Self.sample(tool))
        let rendered = try #require(AnnotationTestBitmap.render([annotation]))
        let name = "\(tool)"
        if ProcessInfo.processInfo.environment["RECORD_GOLDEN"] == "1" {
            try Self.write(rendered.image, name: name)
            Issue.record("recorded golden \(name).png; rerun without RECORD_GOLDEN")
            return
        }
        let golden = try #require(Self.loadGolden(name), "missing Golden/\(name).png; run with RECORD_GOLDEN=1")
        try #require(golden.width == rendered.width && golden.height == rendered.height, "golden size mismatch")
        if tool == .text {
            let expected = try #require(golden.inkBounds())
            let actual = try #require(rendered.inkBounds())
            #expect(Self.close(expected, actual), "ink bounds \(actual) vs golden \(expected)")
        } else {
            let mismatches = Self.mismatchCount(rendered, golden)
            let allowed = Int(Double(rendered.width * rendered.height) * Self.maxMismatchFraction)
            #expect(mismatches <= allowed, "\(name): \(mismatches) pixels differ beyond tolerance")
        }
    }

    private static func close(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= textInkTolerance && abs(a.minY - b.minY) <= textInkTolerance
            && abs(a.maxX - b.maxX) <= textInkTolerance && abs(a.maxY - b.maxY) <= textInkTolerance
    }

    private static func mismatchCount(_ a: AnnotationTestBitmap, _ b: AnnotationTestBitmap) -> Int {
        var count = 0
        for y in 0..<a.height {
            for x in 0..<a.width where a.pixel(x: x, y: y).maxChannelDifference(to: b.pixel(x: x, y: y)) > channelTolerance {
                count += 1
            }
        }
        return count
    }

    private static func loadGolden(_ name: String) -> AnnotationTestBitmap? {
        guard
            let directory = Bundle.module.url(forResource: "Golden", withExtension: nil),
            let source = CGImageSourceCreateWithURL(directory.appendingPathComponent("\(name).png") as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        return AnnotationTestBitmap.from(image)
    }

    private static func write(_ image: CGImage, name: String) throws {
        let url = sourceGoldenDirectory.appendingPathComponent("\(name).png")
        let destination = try #require(
            CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
    }
}
