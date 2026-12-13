import Core
import CoreGraphics
import Testing
@testable import ScreenshotApp

@Suite("FakeCaptureProvider")
struct FakeCaptureProviderTests {
    private let screen = ScreenDescriptor(displayID: 7, frame: CGRect(x: 0, y: 0, width: 100, height: 50))

    @Test func imageHasNativePixelSizeForTheScale() async throws {
        let displays = try await FakeCaptureProvider(scale: 3).captureAll([screen])
        let display = try #require(displays.first)
        #expect(display.image.width == 300)
        #expect(display.image.height == 150)
        #expect(display.scale == 3)
        #expect(display.screen == screen)
    }

    @Test func markerPixelsSitAtTheirKnownCoordinates() async throws {
        let display = try #require(try await FakeCaptureProvider(scale: 2).captureAll([screen]).first)
        let markers = FakeCaptureImage.markers(width: 200, height: 100)

        #expect(markers.count == 4)
        for marker in markers {
            #expect(FakeCaptureImage.pixel(of: display.image, x: marker.x, y: marker.y) == marker.color)
        }
    }

    @Test func checkerboardCellsAlternate() async throws {
        let display = try #require(try await FakeCaptureProvider(scale: 1).captureAll([screen]).first)
        let cell = FakeCaptureImage.CELL_SIZE
        let first = FakeCaptureImage.pixel(of: display.image, x: cell + 1, y: cell * 2 + 1)
        let second = FakeCaptureImage.pixel(of: display.image, x: cell * 2 + 1, y: cell * 2 + 1)
        #expect(first != second)
        #expect([first, second].allSatisfy { [FakeCaptureImage.LIGHT, FakeCaptureImage.DARK].contains($0) })
    }

    @Test func scriptedFailureThrowsTheGivenError() async {
        await #expect(throws: CaptureError.timedOut) {
            _ = try await FakeCaptureProvider(behavior: .fail(.timedOut)).captureAll([screen])
        }
    }

    @Test func emptyScreenListThrowsNoDisplays() async {
        await #expect(throws: CaptureError.noDisplays) {
            _ = try await FakeCaptureProvider().captureAll([])
        }
    }

    @Test func delayStillSucceeds() async throws {
        let displays = try await FakeCaptureProvider(behavior: .delay(.milliseconds(5))).captureAll([screen])
        #expect(displays.count == 1)
    }

    @Test func factoryUsesFakeOnlyWhenAsked() {
        let fake = LaunchOptions.parse(arguments: ["App", LaunchOptions.FAKE_CAPTURE_ARGUMENT], environment: [:])
        #expect(CaptureProviderFactory.provider(options: fake) is FakeCaptureProvider)
        #expect(CaptureProviderFactory.provider(options: .standard) is LiveCaptureProvider)
    }
}
