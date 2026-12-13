import AppKit
import Core

/// A flattened export image and its pixel density (plan §4.9.2).
struct RenderedImage: Sendable {
    let image: CGImage
    /// Pixels per point: the capture scale, or 1 under "Save at 1x".
    let pixelsPerPoint: CGFloat

    /// The image size in points (print size, TIFF size).
    var pointSize: CGSize {
        CGSize(width: CGFloat(image.width) / pixelsPerPoint, height: CGFloat(image.height) / pixelsPerPoint)
    }
}

/// Flattens and encodes through Core (`ImageFlattener`, `ImageEncoder`), mapping failures to `AppError`.
/// The heavy work runs off the main actor (plan §3.7).
enum ExportRenderer {
    private static let ONE_X: CGFloat = 1

    static func render(_ request: ExportRequest) async throws(AppError) -> RenderedImage {
        do {
            let image = try await ImageFlattener.flatten(request)
            return RenderedImage(image: image, pixelsPerPoint: pixelsPerPoint(for: request))
        } catch {
            throw AppError.wrapping(error) { _ in .encodeFailed }
        }
    }

    static func encode(_ rendered: RenderedImage, format: ImageFormat) async throws(AppError) -> Data {
        do {
            return try await ImageEncoder.encode(rendered.image, format: format, pixelsPerPoint: rendered.pixelsPerPoint)
        } catch {
            throw AppError.wrapping(error) { _ in .encodeFailed }
        }
    }

    /// TIFF for the pasteboard (Core encodes only PNG and JPEG), sized in points like the PNG.
    static func encodeTIFF(_ rendered: RenderedImage) async throws(AppError) -> Data {
        guard let data = await tiffData(rendered.image, pointSize: rendered.pointSize) else {
            throw .encodeFailed
        }
        return data
    }

    /// Mirrors `ImageFlattener`: `.oneX` downscales only captures denser than 1×.
    static func pixelsPerPoint(for request: ExportRequest) -> CGFloat {
        let scale = request.capture.scale
        return request.outputScale == .oneX ? min(scale, ONE_X) : scale
    }

    @concurrent
    private nonisolated static func tiffData(_ image: CGImage, pointSize: CGSize) async -> Data? {
        let representation = NSBitmapImageRep(cgImage: image)
        representation.size = pointSize
        return representation.tiffRepresentation
    }
}

/// Builds default file names from the injected clock (plan §4.9.6).
struct ExportNaming: Sendable {
    let clock: any Core.Clock
    let locale: Locale
    let timeZone: TimeZone

    init(clock: any Core.Clock, locale: Locale = .current, timeZone: TimeZone = .current) {
        self.clock = clock
        self.locale = locale
        self.timeZone = timeZone
    }

    func defaultName(for format: ImageFormat) -> String {
        FileNamer.defaultName(at: clock.now, format: format, locale: locale, timeZone: timeZone)
    }
}

extension StoredImageFormat {
    /// The encoder format for this stored choice; quality applies to JPEG only.
    func imageFormat(jpegQuality: Double) -> ImageFormat {
        switch self {
        case .png: .png
        case .jpeg: .jpeg(quality: jpegQuality)
        }
    }
}

/// Atomic file writes shared by Save and Share; failures become `.writeFailed` (NR-2).
enum ExportFileWriter {
    static func write(_ data: Data, to url: URL) throws(AppError) {
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            throw .writeFailed(url: url, underlying: error)
        }
    }
}
