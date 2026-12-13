import AppKit
import Core
import Foundation
import ImageIO
@testable import ScreenshotApp

// Fixtures and fakes for the Export integration tests (plan §5 M5, §6.1).

/// An RGBA8 pixel read back from an image.
nonisolated struct Pixel: Equatable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    static let marker = Pixel(red: 255, green: 0, blue: 0)
    static let background = Pixel(red: 128, green: 128, blue: 128)

    /// True when every channel is within `tolerance` of `other` (JPEG is lossy).
    func isClose(to other: Pixel, tolerance: Int) -> Bool {
        abs(Int(red) - Int(other.red)) <= tolerance
            && abs(Int(green) - Int(other.green)) <= tolerance
            && abs(Int(blue) - Int(other.blue)) <= tolerance
    }
}

enum ExportFixture {
    /// The fake screen: 100 × 50 pt at 2× → a 200 × 100 px capture.
    static let SCREEN_FRAME = CGRect(x: 0, y: 0, width: 100, height: 50)
    static let SCALE = 2
    /// Selection in view points (y up): pixel crop x 20…100, y-down 40…80 → 80 × 40 px.
    static let SELECTION = CGRect(x: 10, y: 10, width: 40, height: 20)
    static let EXPECTED_NATIVE_SIZE = CGSize(width: 80, height: 40)
    static let EXPECTED_ONE_X_SIZE = CGSize(width: 40, height: 20)
    /// Marker square in capture pixels (top-left origin); lands at (10, 10) inside the crop.
    static let MARKER_ORIGIN = (x: 30, y: 50)
    static let MARKER_SIDE = 4
    static let MARKER_IN_CROP = (x: 11, y: 11)
    static let BACKGROUND_IN_CROP = (x: 60, y: 30)
    static let FIXED_DATE = Date(timeIntervalSince1970: 1_700_000_000)
    static let LOCALE = Locale(identifier: "en_US_POSIX")
    static let TIME_ZONE = TimeZone(identifier: "UTC") ?? .gmt
    static let JPEG_TOLERANCE = 24

    static let naming = ExportNaming(clock: FixedClock(now: FIXED_DATE), locale: LOCALE, timeZone: TIME_ZONE)

    static func defaultName(_ format: ImageFormat) -> String {
        FileNamer.defaultName(at: FIXED_DATE, format: format, locale: LOCALE, timeZone: TIME_ZONE)
    }

    static func request(scale: OutputScale = .native, selection: CGRect = SELECTION) throws -> ExportRequest {
        let screen = ScreenDescriptor(displayID: 1, frame: SCREEN_FRAME)
        let capture = CapturedDisplay(screen: screen, image: try captureImage())
        return ExportRequest(capture: capture, selection: selection, annotations: AnnotationDocument(items: []), outputScale: scale)
    }

    /// Grey capture with a red marker square.
    static func captureImage() throws -> CGImage {
        let width = Int(SCREEN_FRAME.width) * SCALE
        let height = Int(SCREEN_FRAME.height) * SCALE
        let context = try makeContext(width: width, height: height)
        context.setFillColor(CGColor(srgbRed: 128 / 255, green: 128 / 255, blue: 128 / 255, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        let markerY = height - MARKER_ORIGIN.y - MARKER_SIDE
        context.fill(CGRect(x: MARKER_ORIGIN.x, y: markerY, width: MARKER_SIDE, height: MARKER_SIDE))
        guard let image = context.makeImage() else { throw FixtureError.imageCreationFailed }
        return image
    }

    static func decode(_ data: Data) throws -> CGImage {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw FixtureError.decodeFailed }
        return image
    }

    static func typeIdentifier(of data: Data) -> String? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap { CGImageSourceGetType($0) as String? }
    }

    static func size(of image: CGImage) -> CGSize {
        CGSize(width: image.width, height: image.height)
    }

    /// The pixel at `(x, y)`, top-left origin, in sRGB.
    static func pixel(of image: CGImage, x: Int, y: Int) throws -> Pixel {
        let context = try makeContext(width: image.width, height: image.height)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let data = context.data else { throw FixtureError.decodeFailed }
        let bytes = data.bindMemory(to: UInt8.self, capacity: context.bytesPerRow * image.height)
        let offset = y * context.bytesPerRow + x * 4
        return Pixel(red: bytes[offset], green: bytes[offset + 1], blue: bytes[offset + 2])
    }

    /// A fresh, empty directory in the test host's temporary folder.
    static func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExportTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func makeContext(width: Int, height: Int) throws -> CGContext {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw FixtureError.imageCreationFailed }
        return context
    }

    enum FixtureError: Error { case imageCreationFailed, decodeFailed }
}

nonisolated struct FixedClock: Core.Clock {
    let now: Date
}

// MARK: - Fakes

final class RecordingPasteboardWriter: PasteboardWriting {
    private(set) var writes: [(png: Data, tiff: Data)] = []
    var error: (any Error)?

    func write(png: Data, tiff: Data) throws {
        if let error { throw error }
        writes.append((png, tiff))
    }
}

final class FakeSavePanel: SavePanelPresenting {
    private(set) var requests: [(name: String, kind: StoredImageFormat)] = []
    /// What the user picks; nil cancels.
    var destination: SaveDestination?

    func chooseDestination(suggestedName: String, kind: StoredImageFormat) async -> SaveDestination? {
        requests.append((suggestedName, kind))
        return destination
    }
}

final class FakePrintRunner: PrintOperationRunning {
    private(set) var operations: [NSPrintOperation] = []
    var confirms = true

    func run(_ operation: NSPrintOperation) -> Bool {
        operations.append(operation)
        return confirms
    }
}

final class FakeSharePicker: SharePickerPresenting {
    private(set) var shared: [(url: URL, anchor: CGRect)] = []
    var choosesService = true

    func share(_ fileURL: URL, anchor: CGRect) async -> Bool {
        shared.append((fileURL, anchor))
        return choosesService
    }
}

/// Builds an `ExportService` from fakes and an isolated `UserDefaults` suite.
final class ExportHarness {
    let preferences: PreferencesStore
    let pasteboard = RecordingPasteboardWriter()
    let savePanel = FakeSavePanel()
    let printRunner = FakePrintRunner()
    let sharePicker = FakeSharePicker()
    let shareDirectory: URL

    init() throws {
        let suite = "ExportTests.\(UUID().uuidString)"
        preferences = PreferencesStore(defaults: UserDefaults(suiteName: suite) ?? .standard)
        preferences.registerDefaults()
        shareDirectory = try ExportFixture.makeTemporaryDirectory()
    }

    func service(pasteboard override: (any PasteboardWriting)? = nil) -> ExportService {
        ExportService(
            preferences: preferences,
            pasteboard: override ?? pasteboard,
            naming: ExportFixture.naming,
            savePanel: savePanel,
            printRunner: printRunner,
            sharePicker: sharePicker,
            shareDirectory: shareDirectory)
    }
}
