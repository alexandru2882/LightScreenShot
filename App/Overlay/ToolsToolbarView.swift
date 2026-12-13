import AppKit
import Core

/// The vertical tools bar (plan §4.6): Pencil, Line, Arrow, Ellipse, Rectangle, Marker, Text, colour
/// swatch, Undo, and a text-size control shown while the text tool is active.
final class ToolsToolbarView: NSVisualEffectView {
    /// Button pitch and bar width (report §4.4).
    static let PITCH: CGFloat = 25
    static let WIDTH: CGFloat = 29
    /// Seven tools, the swatch and Undo.
    static let ITEM_COUNT = Tool.allCases.count + 2
    static let BASE_SIZE = CGSize(width: WIDTH, height: CGFloat(ITEM_COUNT) * PITCH)
    /// Two buttons (larger, smaller) below Undo.
    static let TEXT_SIZE_CONTROL_HEIGHT: CGFloat = 2 * PITCH
    /// Font size change per text-size click or scroll step.
    static let FONT_STEP: CGFloat = 1

    private let toolButtons: [Tool: ToolbarButton]
    let colorButton: ColorSwatchButton
    let undoButton: ToolbarButton
    let textSizeControl: TextSizeControl
    var fontLargerButton: NSButton { textSizeControl.largerButton }

    init(onAction: @escaping (EditorAction) -> Void, onColorRequest: @escaping () -> Void) {
        let full = CGSize(width: Self.WIDTH, height: Self.BASE_SIZE.height + Self.TEXT_SIZE_CONTROL_HEIGHT)
        let slot = { (index: Int) in
            CGRect(x: 0, y: full.height - CGFloat(index + 1) * Self.PITCH, width: Self.WIDTH, height: Self.PITCH)
        }
        var made: [Tool: ToolbarButton] = [:]
        for (index, tool) in Tool.allCases.enumerated() {
            made[tool] = ToolbarButton(
                symbol: tool.symbol, tooltip: tool.tooltip, identifier: "overlay.tool.\(tool)", frame: slot(index)
            ) { onAction(.selectTool(tool)) }
        }
        toolButtons = made
        colorButton = ColorSwatchButton(frame: slot(Tool.allCases.count), handler: onColorRequest)
        undoButton = ToolbarButton(
            symbol: "arrow.uturn.backward", tooltip: "Undo (⌘Z)", identifier: "overlay.tool.undo",
            frame: slot(Tool.allCases.count + 1)
        ) { onAction(.undoButton) }
        textSizeControl = TextSizeControl(
            frame: CGRect(x: 0, y: 0, width: Self.WIDTH, height: Self.TEXT_SIZE_CONTROL_HEIGHT), onAction: onAction)
        super.init(frame: CGRect(origin: .zero, size: full))
        ToolbarBackground.configure(self)
        setAccessibilityIdentifier("overlay.toolsBar")
        let topAnchored: [NSView] = Tool.allCases.compactMap { made[$0] } + [colorButton, undoButton]
        topAnchored.forEach { $0.autoresizingMask = [.minYMargin]; addSubview($0) }
        textSizeControl.autoresizingMask = [.maxYMargin]
        addSubview(textSizeControl)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Highlights, swatch, Undo state and the text-size control from the derived toolbar state (NR-6).
    func apply(_ toolbar: ToolbarState) {
        for (tool, button) in toolButtons { button.isActive = toolbar.activeTool == tool }
        colorButton.color = toolbar.color
        undoButton.isEnabled = toolbar.canUndo
        textSizeControl.isHidden = !toolbar.showsTextSizeControl
    }

    func button(for tool: Tool) -> NSButton? { toolButtons[tool] }
    var toolIdentifiers: [String] { Tool.allCases.map { "overlay.tool.\($0)" } }
    var swatchColor: RGBAColor { colorButton.color }
}

private extension Tool {
    var symbol: String {
        switch self {
        case .pencil: "pencil"
        case .line: "line.diagonal"
        case .arrow: "arrow.up.right"
        case .ellipse: "circle"
        case .rectangle: "rectangle"
        case .marker: "highlighter"
        case .text: "textformat"
        }
    }

    var tooltip: String {
        switch self {
        case .pencil: "Pencil"
        case .line: "Line"
        case .arrow: "Arrow"
        case .ellipse: "Ellipse"
        case .rectangle: "Rectangle"
        case .marker: "Marker"
        case .text: "Text"
        }
    }
}

/// The colour button: a 16×16 swatch of the current colour (G18).
final class ColorSwatchButton: NSButton {
    static let SWATCH_SIDE: CGFloat = 16
    private let handler: () -> Void

    var color: RGBAColor = .defaultRed {
        didSet { if color != oldValue { needsDisplay = true } }
    }

    init(frame: CGRect, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(frame: frame)
        isBordered = false
        title = ""
        toolTip = "Colour"
        setAccessibilityIdentifier("overlay.tool.color")
        setAccessibilityLabel("Colour")
        target = self
        action = #selector(fire)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let side = Self.SWATCH_SIDE
        let swatch = CGRect(x: bounds.midX - side / 2, y: bounds.midY - side / 2, width: side, height: side)
        NSColor(color).setFill()
        swatch.fill()
        NSColor.white.setStroke()
        NSBezierPath(rect: swatch).stroke()
    }

    @objc private func fire() { handler() }
}

/// Font size buttons, also driven by the scroll wheel (G19, plan §4.8).
final class TextSizeControl: NSView {
    let largerButton: ToolbarButton
    let smallerButton: ToolbarButton
    private let onAction: (EditorAction) -> Void

    init(frame: CGRect, onAction: @escaping (EditorAction) -> Void) {
        self.onAction = onAction
        let pitch = ToolsToolbarView.PITCH
        let step = ToolsToolbarView.FONT_STEP
        largerButton = ToolbarButton(
            symbol: "textformat.size.larger", tooltip: "Larger text", identifier: "overlay.tool.fontLarger",
            frame: CGRect(x: 0, y: pitch, width: frame.width, height: pitch)
        ) { onAction(.adjustFontSize(by: step)) }
        smallerButton = ToolbarButton(
            symbol: "textformat.size.smaller", tooltip: "Smaller text", identifier: "overlay.tool.fontSmaller",
            frame: CGRect(x: 0, y: 0, width: frame.width, height: pitch)
        ) { onAction(.adjustFontSize(by: -step)) }
        super.init(frame: frame)
        addSubview(largerButton)
        addSubview(smallerButton)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func scrollWheel(with event: NSEvent) {
        let delta = event.scrollingDeltaY
        guard delta != 0, delta.isFinite else { return }
        onAction(.adjustFontSize(by: delta > 0 ? ToolsToolbarView.FONT_STEP : -ToolsToolbarView.FONT_STEP))
    }
}
