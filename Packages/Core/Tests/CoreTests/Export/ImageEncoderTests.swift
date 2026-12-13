import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Core

@Suite struct ImageEncoderTests {
    private static let pngMagic: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

    @Test func pngIsDefault() async throws {
        #expect(ImageFormat.default == .png)
        let image = try #require(ImageTestSupport.noisyImage(width: 16, height: 16))
        let data = try await ImageEncoder.encode(image, format: .default, pixelsPerPoint: 1)
        #expect(Array(data.prefix(Self.pngMagic.count)) == Self.pngMagic)
        let src = try #require(ImageTestSupport.source(data))
        #expect(CGImageSourceGetType(src) as String? == UTType.png.identifier)
    }

    @Test func jpegUsesConfiguredQuality() async throws {
        let image = try #require(ImageTestSupport.noisyImage())
        let low = try await ImageEncoder.encode(image, format: .jpeg(quality: 0.2), pixelsPerPoint: 1)
        let high = try await ImageEncoder.encode(image, format: .jpeg(quality: 0.95), pixelsPerPoint: 1)
        #expect(low.count < high.count)
        let src = try #require(ImageTestSupport.source(low))
        #expect(CGImageSourceGetType(src) as String? == UTType.jpeg.identifier)
        let decoded = try #require(CGImageSourceCreateImageAtIndex(src, 0, nil))
        #expect(decoded.width == image.width && decoded.height == image.height)
    }

    @Test(arguments: [ImageFormat.png, .jpeg(quality: 0.9)])
    func embedsCaptureColorProfileAndDPI(format: ImageFormat) async throws {
        let p3 = try #require(CGColorSpace(name: CGColorSpace.displayP3))
        let image = try #require(ImageTestSupport.noisyImage(width: 32, height: 32, colorSpace: p3))
        for (ppp, dpi) in [(CGFloat(2), 144.0), (CGFloat(1), 72.0)] {
            let data = try await ImageEncoder.encode(image, format: format, pixelsPerPoint: ppp)
            let src = try #require(ImageTestSupport.source(data))
            let decoded = try #require(CGImageSourceCreateImageAtIndex(src, 0, nil))
            #expect(decoded.colorSpace?.name == CGColorSpace.displayP3)
            let props = ImageTestSupport.properties(data)
            let width = try #require(props[kCGImagePropertyDPIWidth] as? Double)
            let height = try #require(props[kCGImagePropertyDPIHeight] as? Double)
            #expect(abs(width - dpi) < 0.5)
            #expect(abs(height - dpi) < 0.5)
        }
    }

    @Test(arguments: [CGFloat(0), -1, .nan, .infinity])
    func rejectsInvalidPixelsPerPoint(ppp: CGFloat) async throws {
        let image = try #require(ImageTestSupport.noisyImage(width: 4, height: 4))
        await #expect(throws: EncodeError.invalidPixelsPerPoint) {
            try await ImageEncoder.encode(image, format: .png, pixelsPerPoint: ppp)
        }
    }

    @Test func unknownTypeFailsDestinationCreation() throws {
        let image = try #require(ImageTestSupport.noisyImage(width: 4, height: 4))
        #expect(throws: EncodeError.destinationCreationFailed) {
            try ImageEncoder.encodeSync(
                image,
                typeIdentifier: "org.example.not-an-image-type" as CFString,
                properties: [:]
            )
        }
    }

    @Test func finalizeWithoutImageFails() throws {
        let output = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)
        )
        #expect(throws: EncodeError.finalizeFailed) {
            try ImageEncoder.finalize(destination, output: output)
        }
    }

    @Test func dpiIsSeventyTwoTimesPixelsPerPoint() {
        #expect(ImageEncoder.dpi(forPixelsPerPoint: 3) == 216)
    }
}
