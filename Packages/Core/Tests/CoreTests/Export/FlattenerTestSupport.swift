import CoreGraphics
import Foundation
@testable import Core

/// An 8-bit RGB pixel used by the flattener tests.
struct RGB8: Equatable, CustomStringConvertible {
    let r: UInt8
    let g: UInt8
    let b: UInt8

    static let light = RGB8(r: 200, g: 200, b: 200)
    static let dark = RGB8(r: 100, g: 100, b: 100)
    static let markerGreen = RGB8(r: 0, g: 255, b: 0)
    static let red = RGB8(r: 255, g: 0, b: 0)
    static let blue = RGB8(r: 0, g: 0, b: 255)

    var description: String { "(\(r), \(g), \(b))" }
}

/// A marker pixel at image coordinates (pixels, top-left origin, y down).
struct MarkerPixel {
    let x: Int
    let y: Int
    let color: RGB8
}

/// Builds fake captures like the plan's `FakeCaptureProvider` (plan M1): a checkerboard with marker
/// pixels at known image coordinates, in a chosen colour space and scale.
enum FlattenerTestSupport {
    static let CHECKER_CELL = 8
    static let DISPLAY_ID: CGDirectDisplayID = 7
    private static let BYTES_PER_PIXEL = 4

    static var sRGB: CGColorSpace { CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB() }

    /// Background colour of the checkerboard at image pixel (x, y), y down.
    static func checker(x: Int, y: Int) -> RGB8 {
        ((x / CHECKER_CELL) + (y / CHECKER_CELL)).isMultiple(of: 2) ? .light : .dark
    }

    /// A capture whose screen frame is `frame` (Cocoa points) and whose image is `frame × scale` pixels.
    static func capture(
        frame: CGRect,
        scale: CGFloat,
        markers: [MarkerPixel] = [],
        colorSpace: CGColorSpace? = nil
    ) -> CapturedDisplay? {
        let width = Int((frame.width * scale).rounded())
        let height = Int((frame.height * scale).rounded())
        guard let image = checkerboard(width: width, height: height, markers: markers, colorSpace: colorSpace ?? sRGB)
        else { return nil }
        return CapturedDisplay(screen: ScreenDescriptor(displayID: DISPLAY_ID, frame: frame), image: image)
    }

    static func checkerboard(width: Int, height: Int, markers: [MarkerPixel], colorSpace: CGColorSpace) -> CGImage? {
        let markerMap = Dictionary(markers.map { ($0.y * width + $0.x, $0.color) }) { _, last in last }
        let bytes = (0..<(width * height)).flatMap { index -> [UInt8] in
            let pixel = markerMap[index] ?? checker(x: index % width, y: index / width)
            return [pixel.r, pixel.g, pixel.b, UInt8.max]
        }
        return makeImage(bytes: bytes, width: width, height: height, bytesPerPixel: BYTES_PER_PIXEL, space: colorSpace,
                         info: CGImageAlphaInfo.noneSkipLast.rawValue)
    }

    /// A single-channel grey image (non-RGB colour space) for the colour-space fallback.
    static func grayCapture(frame: CGRect) -> CapturedDisplay? {
        let width = Int(frame.width)
        let height = Int(frame.height)
        let bytes = [UInt8](repeating: 128, count: width * height)
        guard let image = makeImage(bytes: bytes, width: width, height: height, bytesPerPixel: 1,
                                    space: CGColorSpaceCreateDeviceGray(), info: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        return CapturedDisplay(screen: ScreenDescriptor(displayID: DISPLAY_ID, frame: frame), image: image)
    }

    private static func makeImage(
        bytes: [UInt8], width: Int, height: Int, bytesPerPixel: Int, space: CGColorSpace, info: UInt32
    ) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8 * bytesPerPixel,
            bytesPerRow: width * bytesPerPixel, space: space, bitmapInfo: CGBitmapInfo(rawValue: info),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    /// Reads every pixel of `image` as sRGB 8-bit, row 0 = top row.
    static func pixels(of image: CGImage) -> PixelGrid? {
        let bytesPerRow = image.width * BYTES_PER_PIXEL
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * image.height)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(
                data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: bytesPerRow, space: sRGB, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        return drawn ? PixelGrid(bytes: buffer, width: image.width, height: image.height) : nil
    }

    static func box(_ rect: CGRect, _ color: RGBAColor, width: CGFloat) -> Annotation {
        Annotation(id: UUID(), displayID: DISPLAY_ID,
                   kind: .rectangle(BoxShape(rect: rect, style: StrokeStyle(color: color, width: width))))
    }
}

/// Pixels of an image, addressed top-left origin (y down).
struct PixelGrid {
    let bytes: [UInt8]
    let width: Int
    let height: Int

    subscript(x: Int, y: Int) -> RGB8 {
        let offset = (y * width + x) * 4
        return RGB8(r: bytes[offset], g: bytes[offset + 1], b: bytes[offset + 2])
    }
}
