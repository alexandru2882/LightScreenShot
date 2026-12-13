import CoreGraphics
import Foundation
@testable import Core

/// RGBA8 pixel read back from an `AnnotationTestBitmap`.
struct AnnotationPixel: Equatable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8
    let alpha: UInt8

    static let white = AnnotationPixel(red: 255, green: 255, blue: 255, alpha: 255)

    func maxChannelDifference(to other: AnnotationPixel) -> Int {
        [
            abs(Int(red) - Int(other.red)),
            abs(Int(green) - Int(other.green)),
            abs(Int(blue) - Int(other.blue)),
            abs(Int(alpha) - Int(other.alpha)),
        ].max() ?? 0
    }
}

/// Immutable RGBA8 snapshot of a rendered sRGB bitmap. `pixel(x:y:)` uses y-up coordinates.
struct AnnotationTestBitmap {
    static let side = 200
    let width: Int
    let height: Int
    let bytes: [UInt8]
    let image: CGImage

    /// Renders `annotations` on a white `side`×`side` sRGB RGBA context.
    static func render(_ annotations: [Annotation], side: Int = side) -> AnnotationTestBitmap? {
        guard let context = makeContext(width: side, height: side) else { return nil }
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        AnnotationRenderer.draw(annotations, in: context)
        return snapshot(context)
    }

    /// Redraws an arbitrary image (e.g. a decoded PNG) into the same pixel format.
    static func from(_ image: CGImage) -> AnnotationTestBitmap? {
        guard let context = makeContext(width: image.width, height: image.height) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return snapshot(context)
    }

    func pixel(x: Int, y: Int) -> AnnotationPixel {
        let row = height - 1 - y
        let offset = (row * width + x) * 4
        return AnnotationPixel(
            red: bytes[offset], green: bytes[offset + 1], blue: bytes[offset + 2], alpha: bytes[offset + 3]
        )
    }

    /// Bounding box (y-up, pixel units) of all non-white pixels, or nil when blank.
    func inkBounds(threshold: Int = 40) -> CGRect? {
        var minX = Int.max, minY = Int.max, maxX = Int.min, maxY = Int.min
        for y in 0..<height {
            for x in 0..<width where pixel(x: x, y: y).maxChannelDifference(to: .white) > threshold {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard minX <= maxX else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    private static func makeContext(width: Int, height: Int) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }

    private static func snapshot(_ context: CGContext) -> AnnotationTestBitmap? {
        guard let data = context.data, let image = context.makeImage() else { return nil }
        let count = context.bytesPerRow * context.height
        let buffer = UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: count)
        return AnnotationTestBitmap(width: context.width, height: context.height, bytes: Array(buffer), image: image)
    }
}

enum AnnotationFixtures {
    static let displayID: CGDirectDisplayID = 1
    static let red = RGBAColor.defaultRed

    static func style(width: CGFloat = 3, color: RGBAColor = red) -> StrokeStyle {
        StrokeStyle(color: color, width: width)
    }

    static func make(_ kind: AnnotationKind, displayID: CGDirectDisplayID = displayID) -> Annotation {
        Annotation(id: UUID(), displayID: displayID, kind: kind)
    }
}
