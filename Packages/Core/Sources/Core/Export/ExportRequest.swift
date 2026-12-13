import CoreGraphics

/// Everything `ImageFlattener` needs to compose one exported image (plan §4.9.2).
public struct ExportRequest: Sendable {
    /// The frozen display the selection lives on.
    public let capture: CapturedDisplay
    /// Selection in overlay view points (bottom-left origin, y up), snapped to the pixel grid.
    public let selection: CGRect
    /// Annotations already filtered to this display, bottom to top.
    public let annotations: AnnotationDocument
    /// Native pixels or "Save at 1x".
    public let outputScale: OutputScale

    public init(capture: CapturedDisplay, selection: CGRect, annotations: AnnotationDocument, outputScale: OutputScale) {
        self.capture = capture
        self.selection = selection
        self.annotations = annotations
        self.outputScale = outputScale
    }
}
