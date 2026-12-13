import CoreGraphics

/// Everything the toolbars show, derived purely from `EditorState` (NR-6, plan §4.6).
public struct ToolbarState: Equatable, Sendable {
    /// A selection exists and the mouse is up (toolbars hide on mouse-down, report §4.2).
    public let isVisible: Bool
    /// Screen owning the selection; nil without a selection.
    public let displayID: CGDirectDisplayID?
    public let activeTool: Tool?
    public let color: RGBAColor
    /// Enabled when History can undo or a text box is open (Undo then discards the box).
    public let canUndo: Bool
    /// The text-size control is shown while the text tool is active.
    public let showsTextSizeControl: Bool
    /// The open box's size, else the session font size.
    public let fontSize: CGFloat
    public let selectionRect: CGRect?
    public let screenBounds: CGRect?

    public init(_ state: EditorState) {
        let selection = state.selection.flatMap { s in s.selection.map { (s.displayID, $0.rect) } }
        isVisible = selection != nil && !state.isMouseDown
        displayID = selection?.0
        activeTool = state.tool
        color = state.color
        canUndo = state.history.canUndo || state.textDraft != nil
        showsTextSizeControl = state.tool == .text
        fontSize = state.textDraft?.fontSize ?? state.fontSize
        selectionRect = selection?.1
        screenBounds = selection.flatMap { state.screenBounds[$0.0] }
    }

    /// The tools bar size: `base` grown by `textSizeControlHeight` while the size control is shown,
    /// so the layout changes whenever the text tool is selected or deselected.
    public func toolsSize(base: CGSize, textSizeControlHeight: CGFloat) -> CGSize {
        guard showsTextSizeControl else { return base }
        return CGSize(width: base.width, height: base.height + textSizeControlHeight)
    }

    /// Toolbar frames from `ToolbarLayout`, or nil while hidden.
    public func frames(actionSize: CGSize, toolsBaseSize: CGSize, textSizeControlHeight: CGFloat) -> ToolbarFrames? {
        guard isVisible, let selectionRect, let screenBounds else { return nil }
        return ToolbarLayout.layout(
            selection: selectionRect, bounds: screenBounds, actionSize: actionSize,
            toolsSize: toolsSize(base: toolsBaseSize, textSizeControlHeight: textSizeControlHeight))
    }
}
