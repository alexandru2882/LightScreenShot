import AppKit
import Core

/// Content view of one overlay panel (plan §4.3): frozen image, annotations, dim and chrome layers,
/// with toolbars and the text box added on top by `OverlayController`. Input goes out as
/// `EditorAction`s through `onAction`; rendering comes in through `render(_:options:)`.
final class OverlayView: NSView {
    let displayID: CGDirectDisplayID
    let capture: CapturedDisplay

    var onAction: (EditorAction) -> Void = { _ in }
    /// Mouse-entered makes the panel key unless the colour panel is open (E5).
    var isColorPanelVisible: () -> Bool = { false }
    var requestKey: (NSWindow?) -> Void = { $0?.makeKey() }
    var onCursor: (CursorKind) -> Void = { _ in }
    /// Cmd editing keys for the open text box (plan §4.5).
    var onEditText: (TextEditCommand) -> Void = { _ in }

    private let imageView: FrozenImageView
    private let canvas: AnnotationCanvasView
    private let dim: DimView
    private let chrome: SelectionChromeView
    private(set) var state: EditorState?
    private(set) var options = OverlayOptions(saveAt1x: false, showShareButton: false)
    /// Last pointer position over this view, for the brush circle.
    var pointer: CGPoint?
    var trackingArea: NSTrackingArea?
    /// The selection as an accessibility child (frame = selection rect); nil without a selection.
    private var selectionElement: NSAccessibilityElement?

    init(capture: CapturedDisplay) {
        self.displayID = capture.screen.displayID
        self.capture = capture
        let bounds = CGRect(origin: .zero, size: capture.screen.frame.size)
        imageView = FrozenImageView(capture: capture, frame: bounds)
        canvas = AnnotationCanvasView(frame: bounds)
        dim = DimView(frame: bounds)
        chrome = SelectionChromeView(frame: bounds)
        super.init(frame: bounds)
        [imageView, canvas, dim, chrome].forEach(addSubview)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityIdentifier(Self.ACCESSIBILITY_ID)
        setAccessibilityLabel("Screenshot overlay")
    }

    /// UI tests find overlays by this identifier; the accessibility value is the size badge text.
    static let ACCESSIBILITY_ID = "overlay"
    /// The selection child element; its frame is the selection rect.
    static let SELECTION_ACCESSIBILITY_ID = "overlay.selection"
    static let SELECTION_ACCESSIBILITY_LABEL = "Selection"

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // MARK: - Test and controller accessors

    /// The four passive layers, bottom to top.
    var layerViews: [NSView] { [imageView, canvas, dim, chrome] }
    var imageLayer: CALayer? { imageView.layer }
    var dimHole: CGRect? { dim.hole }
    var renderedAnnotationCount: Int { canvas.annotations.count }
    var badgeText: String? { chrome.model.badgeText }
    var isTextBoxOpen: Bool { state?.textDraft != nil }

    // MARK: - Rendering

    func render(_ state: EditorState, options: OverlayOptions) {
        self.state = state
        self.options = options
        canvas.annotations = state.annotations(on: displayID)
        let rect = selectionRect(in: state)
        dim.hole = rect
        updateSelectionElement(rect)
        refreshChrome()
    }

    override func accessibilityChildren() -> [Any]? {
        let children = super.accessibilityChildren() ?? []
        return selectionElement.map { children + [$0] } ?? children
    }

    /// Recomputes the chrome from the last state and the pointer (also on mouse moves).
    func refreshChrome() {
        guard let state else { return }
        let rect = selectionRect(in: state)
        let badge = rect.map { SizeBadge.text(for: $0, scale: capture.scale, saveAt1x: options.saveAt1x) }
        chrome.model = SelectionChromeModel(selection: rect, badgeText: badge, brush: brush(in: state))
        setAccessibilityValue(badge ?? "")
    }

    /// The selection rect when this screen owns the selection.
    func selectionState(in state: EditorState) -> SelectionState? {
        guard let owner = state.selection, owner.displayID == displayID else { return nil }
        return owner
    }

    private func selectionRect(in state: EditorState) -> CGRect? {
        selectionState(in: state)?.selection?.rect
    }

    private func updateSelectionElement(_ rect: CGRect?) {
        guard let rect else {
            selectionElement = nil
            return
        }
        let element = selectionElement ?? Self.makeSelectionElement(parent: self)
        element.setAccessibilityFrameInParentSpace(rect)
        selectionElement = element
    }

    private static func makeSelectionElement(parent: NSView) -> NSAccessibilityElement {
        let element = NSAccessibilityElement()
        element.setAccessibilityRole(.group)
        element.setAccessibilityIdentifier(SELECTION_ACCESSIBILITY_ID)
        element.setAccessibilityLabel(SELECTION_ACCESSIBILITY_LABEL)
        element.setAccessibilityParent(parent)
        return element
    }

    private func brush(in state: EditorState) -> BrushCircle? {
        guard let tool = state.tool, tool != .text, let pointer else { return nil }
        return BrushCircle(center: pointer, diameter: state.lineWidth)
    }
}
