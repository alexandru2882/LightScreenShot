import UniformTypeIdentifiers

/// File format for Save and Share (plan §4.9.3). Copy is always PNG + TIFF.
///
/// The JPEG quality is stored as given; read `quality` for the value actually used,
/// clamped to `JPEG_QUALITY_RANGE` (a non-finite value falls back to the default).
public enum ImageFormat: Equatable, Sendable {
    case png
    case jpeg(quality: Double)

    public static let DEFAULT_JPEG_QUALITY: Double = 0.9
    public static let JPEG_QUALITY_RANGE: ClosedRange<Double> = 0.1...1.0

    /// The default export format (matches the `imageFormat` preference default, plan §3.9).
    public static let `default`: ImageFormat = .png

    /// JPEG at the default quality.
    public static let defaultJPEG: ImageFormat = .jpeg(quality: DEFAULT_JPEG_QUALITY)

    public var utType: UTType {
        switch self {
        case .png: .png
        case .jpeg: .jpeg
        }
    }

    public var fileExtension: String {
        switch self {
        case .png: "png"
        case .jpeg: "jpg"
        }
    }

    /// Effective lossy compression quality; `nil` for lossless formats.
    public var quality: Double? {
        switch self {
        case .png:
            return nil
        case .jpeg(let raw):
            return Self.effectiveJPEGQuality(raw)
        }
    }

    /// JPEG quality actually used for `raw`: missing or non-finite falls back to
    /// `DEFAULT_JPEG_QUALITY`, anything else is clamped to `JPEG_QUALITY_RANGE`.
    public static func effectiveJPEGQuality(_ raw: Double?) -> Double {
        guard let raw, raw.isFinite else { return DEFAULT_JPEG_QUALITY }
        return raw.clamped(to: JPEG_QUALITY_RANGE)
    }
}
