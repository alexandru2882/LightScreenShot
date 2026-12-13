#if DEBUG
import CoreGraphics
import Foundation

/// The generated frozen image of `FakeCaptureProvider` (plan §5 M1): a grey checkerboard with four
/// coloured marker pixels at known coordinates, so tests can check where pixels land after export.
nonisolated enum FakeCaptureImage {
    /// One RGBA pixel, 8 bits per channel.
    struct Pixel: Equatable, Sendable {
        let red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8
    }

    /// A marker pixel in image coordinates (top-left origin, y down).
    struct Marker: Equatable, Sendable {
        let x: Int, y: Int
        let color: Pixel
    }

    static let CELL_SIZE = 16
    /// Distance of the corner markers from the image edges, in pixels.
    static let MARKER_INSET = 8
    static let LIGHT = Pixel(red: 0xCC, green: 0xCC, blue: 0xCC, alpha: 0xFF)
    static let DARK = Pixel(red: 0x88, green: 0x88, blue: 0x88, alpha: 0xFF)
    static let RED = Pixel(red: 0xFF, green: 0, blue: 0, alpha: 0xFF)
    static let GREEN = Pixel(red: 0, green: 0xFF, blue: 0, alpha: 0xFF)
    static let BLUE = Pixel(red: 0, green: 0, blue: 0xFF, alpha: 0xFF)
    static let MAGENTA = Pixel(red: 0xFF, green: 0, blue: 0xFF, alpha: 0xFF)
    private static let BYTES_PER_PIXEL = 4
    private static let BITS_PER_COMPONENT = 8

    /// Top-left red, top-right green, bottom-left blue, centre magenta.
    static func markers(width: Int, height: Int) -> [Marker] {
        let inset = MARKER_INSET
        return [
            Marker(x: inset, y: inset, color: RED),
            Marker(x: width - 1 - inset, y: inset, color: GREEN),
            Marker(x: inset, y: height - 1 - inset, color: BLUE),
            Marker(x: width / 2, y: height / 2, color: MAGENTA),
        ]
    }

    /// The checkerboard image in sRGB, or nil for a non-positive size.
    static func make(width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0 else { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * BYTES_PER_PIXEL)
        for y in 0..<height {
            for x in 0..<width {
                write(cellColor(x: x, y: y), at: x, y, width: width, into: &bytes)
            }
        }
        for marker in markers(width: width, height: height) where (0..<width).contains(marker.x) && (0..<height).contains(marker.y) {
            write(marker.color, at: marker.x, marker.y, width: width, into: &bytes)
        }
        return image(from: bytes, width: width, height: height)
    }

    /// Reads one pixel (top-left origin) by redrawing the image into an sRGB RGBA buffer.
    static func pixel(of image: CGImage, x: Int, y: Int) -> Pixel? {
        guard (0..<image.width).contains(x), (0..<image.height).contains(y),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: BYTES_PER_PIXEL)
        let drawn: Bool = bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: BITS_PER_COMPONENT,
                bytesPerRow: BYTES_PER_PIXEL, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            // Shift the image so pixel (x, y) lands on the single destination pixel (y-up context).
            let origin = CGPoint(x: -x, y: y - (image.height - 1))
            context.draw(image, in: CGRect(origin: origin, size: CGSize(width: image.width, height: image.height)))
            return true
        }
        guard drawn else { return nil }
        return Pixel(red: bytes[0], green: bytes[1], blue: bytes[2], alpha: bytes[3])
    }

    private static func cellColor(x: Int, y: Int) -> Pixel {
        (x / CELL_SIZE + y / CELL_SIZE).isMultiple(of: 2) ? LIGHT : DARK
    }

    private static func write(_ pixel: Pixel, at x: Int, _ y: Int, width: Int, into bytes: inout [UInt8]) {
        let index = (y * width + x) * BYTES_PER_PIXEL
        bytes[index] = pixel.red
        bytes[index + 1] = pixel.green
        bytes[index + 2] = pixel.blue
        bytes[index + 3] = pixel.alpha
    }

    private static func image(from bytes: [UInt8], width: Int, height: Int) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: BITS_PER_COMPONENT,
            bitsPerPixel: BITS_PER_COMPONENT * BYTES_PER_PIXEL, bytesPerRow: width * BYTES_PER_PIXEL,
            space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}
#endif
