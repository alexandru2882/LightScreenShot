import CoreGraphics
import Foundation
import Testing
@testable import Core

@Suite struct ImageFlattenerTests {
    private typealias Support = FlattenerTestSupport
    private static let red = RGBAColor(red: 1, green: 0, blue: 0, alpha: 1)
    private static let blue = RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)

    private func request(
        _ capture: CapturedDisplay,
        _ selection: CGRect,
        _ annotations: [Annotation] = [],
        _ scale: OutputScale = .native
    ) -> ExportRequest {
        ExportRequest(capture: capture, selection: selection,
                      annotations: AnnotationDocument(items: annotations), outputScale: scale)
    }

    private func size(_ image: CGImage) -> String { "\(image.width)x\(image.height)" }

    // MARK: - Size

    @Test func cropAtNativePixels() async throws {
        let capture = try #require(Support.capture(frame: CGRect(x: 0, y: 0, width: 300, height: 200), scale: 2))
        let image = try await ImageFlattener.flatten(request(capture, CGRect(x: 10, y: 20, width: 100, height: 50)))
        #expect(image.width == 200)
        #expect(image.height == 100)
    }

    @Test func saveAt1xUsesOneOverScale() async throws {
        let capture = try #require(Support.capture(frame: CGRect(x: 0, y: 0, width: 100, height: 60), scale: 3))
        let selection = CGRect(x: 10, y: 10, width: 50, height: 20)
        let oneX = try await ImageFlattener.flatten(request(capture, selection, [], .oneX))
        let native = try await ImageFlattener.flatten(request(capture, selection, [], .native))
        #expect(size(oneX) == "50x20")
        #expect(size(native) == "150x60")
    }

    @Test func saveAt1xOnOneXCaptureKeepsPixels() async throws {
        let capture = try #require(Support.capture(frame: CGRect(x: 0, y: 0, width: 100, height: 60), scale: 1))
        let image = try await ImageFlattener.flatten(request(capture, CGRect(x: 5, y: 5, width: 40, height: 30), [], .oneX))
        #expect(size(image) == "40x30")
        let grid = try #require(Support.pixels(of: image))
        #expect(grid[0, 0] == Support.checker(x: 5, y: 25))
    }

    @Test(arguments: [CGFloat(1), 1.5, 2, 3])
    func exportedSizeEqualsSizeBadge(scale: CGFloat) async throws {
        let capture = try #require(Support.capture(frame: CGRect(x: 0, y: 0, width: 400, height: 300), scale: scale))
        let raw = [
            CGRect(x: 12.3, y: 7.77, width: 101.49, height: 55.55),
            CGRect(x: 0.2, y: 0.4, width: 3.3, height: 2.6),
            CGRect(x: 250.25, y: 100.1, width: 149.6, height: 199.9),
            CGRect(x: 0, y: 0, width: 400, height: 300),
            CGRect(x: 33.33, y: 66.67, width: 77.77, height: 11.11),
        ]
        for selection in raw.map({ CoordinateSpace.snapped($0, scale: scale) }) {
            for saveAt1x in [false, true] {
                let image = try await ImageFlattener.flatten(request(capture, selection, [], saveAt1x ? .oneX : .native))
                let badge = SizeBadge.text(for: selection, scale: capture.scale, saveAt1x: saveAt1x)
                #expect(size(image) == badge, "selection \(selection) scale \(scale) 1x \(saveAt1x)")
            }
        }
    }

    // MARK: - Pixels

    @Test func markerPixelLandsAtExpectedCoordinate() async throws {
        // 200×100 pt at 2× → 400×200 px. Selection (50, 20, 60×50) pt, y-up:
        // x 100..<220 px; y-down top = (100 − 70) × 2 = 60, so rows 60..<160.
        let markers = [
            MarkerPixel(x: 130, y: 90, color: .markerGreen),
            MarkerPixel(x: 219, y: 159, color: .blue),
            MarkerPixel(x: 99, y: 90, color: .red),
        ]
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        let capture = try #require(Support.capture(frame: frame, scale: 2, markers: markers))
        let image = try await ImageFlattener.flatten(request(capture, CGRect(x: 50, y: 20, width: 60, height: 50)))
        let grid = try #require(Support.pixels(of: image))
        #expect(size(image) == "120x100")
        #expect(grid[30, 30] == .markerGreen)
        #expect(grid[119, 99] == .blue)
        #expect(grid[0, 30] == Support.checker(x: 100, y: 90))
    }

    @Test func includesAnnotationsInOrderAndClipsOutside() async throws {
        // 200×100 pt at 2×. Selection (20, 10, 80×50) pt → 160×100 px at image x 40, row 80.
        // The rectangle (60, 30)–(160, 130) pt sticks out of the selection at the right and top.
        let capture = try #require(Support.capture(frame: CGRect(x: 0, y: 0, width: 200, height: 100), scale: 2))
        let selection = CGRect(x: 20, y: 10, width: 80, height: 50)
        let rect = CGRect(x: 60, y: 30, width: 100, height: 100)
        let redBox = Support.box(rect, Self.red, width: 4)
        let blueBox = Support.box(rect, Self.blue, width: 4)

        let single = try await ImageFlattener.flatten(request(capture, selection, [redBox]))
        let singleGrid = try #require(Support.pixels(of: single))
        #expect(size(single) == "160x100")
        #expect(singleGrid[80, 30] == .red)                                  // left edge at x = 60 pt
        #expect(singleGrid[120, 30] == Support.checker(x: 160, y: 110))      // interior untouched

        let redThenBlue = try await ImageFlattener.flatten(request(capture, selection, [redBox, blueBox]))
        let blueThenRed = try await ImageFlattener.flatten(request(capture, selection, [blueBox, redBox]))
        #expect(try #require(Support.pixels(of: redThenBlue))[80, 30] == .blue)
        #expect(try #require(Support.pixels(of: blueThenRed))[80, 30] == .red)
        #expect(size(redThenBlue) == "160x100")
    }

    @Test func selectionPartlyOutsideCaptureIsClippedAndStaysAligned() async throws {
        // 100×50 pt at 2×. Selection (80, 30, 40×40) pt overflows right and top:
        // x 160..<240 px clipped to 160..<200; rows −40..<40 clipped to 0..<40.
        let frame = CGRect(x: 0, y: 0, width: 100, height: 50)
        let capture = try #require(Support.capture(
            frame: frame, scale: 2, markers: [MarkerPixel(x: 170, y: 10, color: .markerGreen)]))
        let box = Support.box(CGRect(x: 90, y: 0, width: 100, height: 100), Self.red, width: 4)
        let image = try await ImageFlattener.flatten(request(capture, CGRect(x: 80, y: 30, width: 40, height: 40), [box]))
        let grid = try #require(Support.pixels(of: image))
        #expect(size(image) == "40x40")
        #expect(grid[10, 10] == .markerGreen)
        #expect(grid[20, 20] == .red)                                        // left edge at x = 90 pt
    }

    // MARK: - Colour space

    @Test(arguments: [OutputScale.native, .oneX])
    func preservesCaptureColorSpace(outputScale: OutputScale) async throws {
        let p3 = try #require(CGColorSpace(name: CGColorSpace.displayP3))
        let capture = try #require(Support.capture(
            frame: CGRect(x: 0, y: 0, width: 50, height: 40), scale: 2, colorSpace: p3))
        let image = try await ImageFlattener.flatten(
            request(capture, CGRect(x: 5, y: 5, width: 20, height: 10), [], outputScale))
        #expect(image.colorSpace?.name == CGColorSpace.displayP3)
        #expect(image.alphaInfo == .noneSkipLast)
    }

    @Test func nonRGBCaptureFallsBackToSRGB() async throws {
        let capture = try #require(Support.grayCapture(frame: CGRect(x: 0, y: 0, width: 30, height: 20)))
        let image = try await ImageFlattener.flatten(request(capture, CGRect(x: 2, y: 2, width: 10, height: 10)))
        #expect(image.colorSpace?.name == CGColorSpace.sRGB)
        #expect(size(image) == "10x10")
    }

    // MARK: - Errors

    @Test(arguments: [
        CGRect(x: 10, y: 10, width: 0, height: 20),
        CGRect(x: 10, y: 10, width: 0.2, height: 0.2),
        CGRect(x: 500, y: 500, width: 20, height: 20),
        CGRect(x: -50, y: -50, width: 20, height: 20),
    ])
    func emptySelectionThrows(selection: CGRect) async throws {
        let capture = try #require(Support.capture(frame: CGRect(x: 0, y: 0, width: 100, height: 60), scale: 1))
        await #expect(throws: FlattenError.emptySelection) {
            try await ImageFlattener.flatten(request(capture, selection))
        }
    }

    @Test func contextCreationFailureIsExplicit() throws {
        #expect(throws: FlattenError.contextCreationFailed) {
            try ImageFlattener.makeContext(width: 0, height: 0, colorSpace: Support.sRGB)
        }
    }

    @Test func requestKeepsItsValues() throws {
        let capture = try #require(Support.capture(frame: CGRect(x: 0, y: 0, width: 10, height: 10), scale: 1))
        let box = Support.box(CGRect(x: 1, y: 1, width: 2, height: 2), Self.red, width: 1)
        let req = request(capture, CGRect(x: 1, y: 2, width: 3, height: 4), [box], .oneX)
        #expect(req.selection == CGRect(x: 1, y: 2, width: 3, height: 4))
        #expect(req.annotations.items == [box])
        #expect(req.outputScale == .oneX)
        #expect(req.capture.screen.displayID == Support.DISPLAY_ID)
    }
}
