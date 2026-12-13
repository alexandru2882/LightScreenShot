import CoreGraphics
import Foundation
import ImageIO

/// Test helpers that build synthetic images and decode encoded data.
enum ImageTestSupport {
    /// A deterministic noisy RGB image (high entropy, so JPEG quality changes the size).
    static func noisyImage(width: Int = 128, height: Int = 128, colorSpace: CGColorSpace? = nil) -> CGImage? {
        guard let space = colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let bytesPerRow = width * 4
        var generator = SplitMix(seed: 42)
        let pixels = (0..<(bytesPerRow * height)).map { _ in UInt8.random(in: 0...255, using: &generator) }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: bytesPerRow,
            space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    static func source(_ data: Data) -> CGImageSource? {
        CGImageSourceCreateWithData(data as CFData, nil)
    }

    static func properties(_ data: Data) -> [CFString: Any] {
        guard let src = source(data),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
        else { return [:] }
        return props
    }
}

/// Small seeded PRNG so test images are reproducible.
struct SplitMix: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
