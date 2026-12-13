import Testing
import UniformTypeIdentifiers
@testable import Core

@Suite struct ImageFormatTests {
    @Test func pngProperties() {
        #expect(ImageFormat.png.utType == .png)
        #expect(ImageFormat.png.fileExtension == "png")
        #expect(ImageFormat.png.quality == nil)
    }

    @Test func jpegProperties() {
        let format = ImageFormat.jpeg(quality: 0.5)
        #expect(format.utType == .jpeg)
        #expect(format.fileExtension == "jpg")
        #expect(format.quality == 0.5)
    }

    @Test func jpegQualityIsClamped() {
        #expect(ImageFormat.jpeg(quality: 0).quality == ImageFormat.JPEG_QUALITY_RANGE.lowerBound)
        #expect(ImageFormat.jpeg(quality: 7).quality == ImageFormat.JPEG_QUALITY_RANGE.upperBound)
        #expect(ImageFormat.jpeg(quality: .nan).quality == ImageFormat.DEFAULT_JPEG_QUALITY)
    }

    @Test func effectiveJPEGQualitySanitizesRawValues() {
        #expect(ImageFormat.effectiveJPEGQuality(nil) == ImageFormat.DEFAULT_JPEG_QUALITY)
        #expect(ImageFormat.effectiveJPEGQuality(.infinity) == ImageFormat.DEFAULT_JPEG_QUALITY)
        #expect(ImageFormat.effectiveJPEGQuality(0) == ImageFormat.JPEG_QUALITY_RANGE.lowerBound)
        #expect(ImageFormat.effectiveJPEGQuality(2) == ImageFormat.JPEG_QUALITY_RANGE.upperBound)
        #expect(ImageFormat.effectiveJPEGQuality(0.5) == 0.5)
    }

    @Test func defaultJPEGUsesDefaultQuality() {
        #expect(ImageFormat.DEFAULT_JPEG_QUALITY == 0.9)
        #expect(ImageFormat.defaultJPEG == .jpeg(quality: 0.9))
    }

    @Test func outputScaleCases() {
        #expect(OutputScale.native != OutputScale.oneX)
    }
}
