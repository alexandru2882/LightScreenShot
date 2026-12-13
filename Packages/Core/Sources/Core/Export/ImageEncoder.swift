import CoreGraphics
import Foundation
import ImageIO

/// Errors raised while encoding an image (plan §4.9.3).
public enum EncodeError: Error, Equatable, Sendable {
    /// `pixelsPerPoint` was zero, negative or not finite.
    case invalidPixelsPerPoint
    /// ImageIO could not create a destination for the requested type.
    case destinationCreationFailed
    /// ImageIO failed to write the image data.
    case finalizeFailed
}

/// Encodes a composed image to PNG or JPEG data with ImageIO (plan §4.9.3, §4.9.4).
///
/// The image's own colour space is embedded as its ICC profile (ImageIO does this for
/// the colour space attached to the `CGImage`), so a Display P3 capture stays P3.
public enum ImageEncoder {
    /// DPI of a 1× image; files carry `BASE_DPI × pixelsPerPoint` so they open at point size.
    public static let BASE_DPI: CGFloat = 72

    private static let SINGLE_IMAGE = 1

    /// Encodes `image` in `format`, off the caller's actor.
    /// - Parameter pixelsPerPoint: pixels per point of `image` (2 at native Retina, 1 at 1×).
    @concurrent
    public nonisolated static func encode(
        _ image: CGImage,
        format: ImageFormat,
        pixelsPerPoint: CGFloat
    ) async throws -> Data {
        guard pixelsPerPoint.isFinite, pixelsPerPoint > 0 else {
            throw EncodeError.invalidPixelsPerPoint
        }
        return try encodeSync(
            image,
            typeIdentifier: format.utType.identifier as CFString,
            properties: properties(for: format, pixelsPerPoint: pixelsPerPoint)
        )
    }

    /// DPI written into the file metadata for a given pixel density.
    static func dpi(forPixelsPerPoint pixelsPerPoint: CGFloat) -> CGFloat {
        BASE_DPI * pixelsPerPoint
    }

    /// Synchronous ImageIO pipeline; internal so tests can exercise failure paths.
    static func encodeSync(
        _ image: CGImage,
        typeIdentifier: CFString,
        properties: [CFString: Any]
    ) throws -> Data {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, typeIdentifier, SINGLE_IMAGE, nil) else {
            throw EncodeError.destinationCreationFailed
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        return try finalize(destination, output: output)
    }

    /// Finalizes `destination` and returns the bytes it wrote into `output`.
    static func finalize(_ destination: CGImageDestination, output: NSMutableData) throws -> Data {
        guard CGImageDestinationFinalize(destination) else {
            throw EncodeError.finalizeFailed
        }
        return Data(output)
    }

    private static func properties(for format: ImageFormat, pixelsPerPoint: CGFloat) -> [CFString: Any] {
        let dpi = dpi(forPixelsPerPoint: pixelsPerPoint)
        let base: [CFString: Any] = [
            kCGImagePropertyDPIWidth: dpi,
            kCGImagePropertyDPIHeight: dpi,
        ]
        guard let quality = format.quality else { return base }
        return base.merging([kCGImageDestinationLossyCompressionQuality: quality]) { _, new in new }
    }
}
