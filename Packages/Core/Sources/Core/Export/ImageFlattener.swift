import CoreGraphics

/// Errors raised while composing an export image (plan §4.9.2).
public enum FlattenError: Error, Equatable, Sendable {
    /// The selection covers no pixel of the capture (zero size, or entirely off the image).
    case emptySelection
    /// Core Graphics could not create the bitmap context.
    case contextCreationFailed
    /// Core Graphics could not produce an image from the bitmap context.
    case imageCreationFailed
}

/// Composes the exported image: one crop of the capture plus one vector pass of the annotations
/// (plan §4.9.1–4.9.2, report §4.3), optionally downscaled to point size (NR-4: factor `1/scale`).
///
/// The output is opaque (`noneSkipLast`) in the capture's colour space, or sRGB when the capture
/// has no RGB colour space. A selection that overflows the capture is clipped to the image; the
/// annotations stay aligned with the crop because they are placed relative to the pixel crop rect.
public enum ImageFlattener {
    private static let BITS_PER_COMPONENT = 8
    private static let NO_DOWNSCALE: CGFloat = 1
    private static let MIN_SIDE = 1

    /// Composes `request` off the caller's actor.
    @concurrent
    public nonisolated static func flatten(_ request: ExportRequest) async throws -> CGImage {
        try flattenSync(request)
    }

    static func flattenSync(_ request: ExportRequest) throws -> CGImage {
        let capture = request.capture
        let cropRect = try pixelCropRect(for: request)
        guard let crop = capture.image.cropping(to: cropRect) else { throw FlattenError.emptySelection }
        let space = outputColorSpace(for: capture.image)
        let context = try makeContext(width: crop.width, height: crop.height, colorSpace: space)
        context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
        placeAnnotationSpace(in: context, cropRect: cropRect, capture: capture)
        AnnotationRenderer.draw(request.annotations.items, in: context)
        let composed = try image(from: context)
        guard request.outputScale == .oneX, capture.scale > NO_DOWNSCALE else { return composed }
        return try downscaled(composed, by: capture.scale, colorSpace: space)
    }

    /// The selection's integral pixel rect (y down), clipped to the capture image.
    private static func pixelCropRect(for request: ExportRequest) throws -> CGRect {
        let capture = request.capture
        let pixelRect = CoordinateSpace.pixelRect(
            for: request.selection, viewHeight: capture.screen.frame.height, scale: capture.scale)
        let imageBounds = CGRect(x: 0, y: 0, width: capture.image.width, height: capture.image.height)
        let clipped = pixelRect.intersection(imageBounds)
        guard !clipped.isNull, clipped.width > 0, clipped.height > 0 else { throw FlattenError.emptySelection }
        return clipped
    }

    /// Maps view points (y up) onto the crop's pixels (y up): a view point `(x, y)` lands at
    /// `(x·s − crop.minX, y·s − (viewHeight·s − crop.maxY))`, where `crop` is y-down image pixels.
    /// For an unclipped snapped selection this equals `scaleBy(s)` after `translateBy(−sel.minX, −sel.minY)`.
    private static func placeAnnotationSpace(in context: CGContext, cropRect: CGRect, capture: CapturedDisplay) {
        let scale = capture.scale
        let viewHeightInPixels = capture.screen.frame.height * scale
        context.translateBy(x: -cropRect.minX, y: -(viewHeightInPixels - cropRect.maxY))
        context.scaleBy(x: scale, y: scale)
    }

    /// Redraws `image` at `1/scale` of its size (each side rounded, at least 1 px), high interpolation.
    private static func downscaled(_ image: CGImage, by scale: CGFloat, colorSpace: CGColorSpace) throws -> CGImage {
        let width = max(MIN_SIDE, Int((CGFloat(image.width) / scale).rounded()))
        let height = max(MIN_SIDE, Int((CGFloat(image.height) / scale).rounded()))
        let context = try makeContext(width: width, height: height, colorSpace: colorSpace)
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return try self.image(from: context)
    }

    /// The capture's colour space when it is RGB, otherwise sRGB.
    static func outputColorSpace(for image: CGImage) -> CGColorSpace {
        if let space = image.colorSpace, space.model == .rgb { return space }
        return CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    }

    /// An opaque 8-bit RGB bitmap context; throws `.contextCreationFailed` when Core Graphics refuses it.
    static func makeContext(width: Int, height: Int, colorSpace: CGColorSpace) throws -> CGContext {
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: BITS_PER_COMPONENT,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { throw FlattenError.contextCreationFailed }
        return context
    }

    private static func image(from context: CGContext) throws -> CGImage {
        guard let image = context.makeImage() else { throw FlattenError.imageCreationFailed }
        return image
    }
}
