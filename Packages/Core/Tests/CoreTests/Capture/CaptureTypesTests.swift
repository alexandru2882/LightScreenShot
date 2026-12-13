import CoreGraphics
import Testing
@testable import Core

@Suite struct CaptureTypesTests {
    @Test func scaleIsImagePixelsPerPoint() throws {
        // Arrange
        let image = try #require(ImageTestSupport.noisyImage(width: 200, height: 100))
        let screen = ScreenDescriptor(displayID: 7, frame: CGRect(x: -100, y: 0, width: 100, height: 50))

        // Act
        let display = CapturedDisplay(screen: screen, image: image)

        // Assert
        #expect(display.scale == 2)
        #expect(display.screen == screen)
        #expect(display.image.width == 200)
    }

    @Test func zeroWidthScreenFallsBackToScaleOne() throws {
        let image = try #require(ImageTestSupport.noisyImage(width: 10, height: 10))
        let screen = ScreenDescriptor(displayID: 1, frame: .zero)
        #expect(CapturedDisplay(screen: screen, image: image).scale == 1)
    }

    @Test func captureErrorsAreEquatable() {
        #expect(CaptureError.displayNotFound(3) == .displayNotFound(3))
        #expect(CaptureError.captureFailed("a") != .captureFailed("b"))
        #expect(CaptureError.permissionDenied != .timedOut)
    }
}
