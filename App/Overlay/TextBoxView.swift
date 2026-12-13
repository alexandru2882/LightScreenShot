import AppKit
import Core

/// The open text box of the text tool (plan §4.8): a transparent `NSTextView` at the draft's frame,
/// system font at the draft's size and colour, no insets or padding, Return and Tab literal.
///
/// The view spans the draft frame plus `TextDraft.MARGIN`; clicks on that margin fall through to the
/// overlay view, where the reducer turns them into a drag of the box.
final class TextBoxView: NSView, NSTextViewDelegate {
    let textView: NSTextView
    /// The `TextDraft.id` this box edits; a different id means a different box.
    private(set) var draftID: UUID
    private let onAction: (EditorAction) -> Void
    /// Wide enough that text only breaks at newlines (the draft frame grows with the content).
    private static let UNBOUNDED: CGFloat = 1_000_000

    init(draft: TextDraft, onAction: @escaping (EditorAction) -> Void) {
        draftID = draft.id
        self.onAction = onAction
        textView = NSTextView(frame: .zero)
        super.init(frame: .zero)
        configureTextView()
        addSubview(textView)
        apply(draft)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    private func configureTextView() {
        textView.drawsBackground = false
        textView.isRichText = false
        textView.isFieldEditor = false
        textView.allowsUndo = true
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = false
        textView.textContainer?.containerSize = CGSize(width: Self.UNBOUNDED, height: Self.UNBOUNDED)
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.setAccessibilityIdentifier("overlay.textBox")
        textView.delegate = self
    }

    /// Follows the draft: frame, text (only when it differs, so typing keeps the caret), font, colour.
    func apply(_ draft: TextDraft) {
        let margin = TextDraft.MARGIN
        frame = draft.frame.insetBy(dx: -margin, dy: -margin)
        textView.frame = CGRect(x: margin, y: margin, width: draft.frame.width, height: draft.frame.height)
        if textView.string != draft.string { textView.string = draft.string }
        let font = NSFont.systemFont(ofSize: draft.fontSize)
        let color = NSColor(draft.color)
        if textView.font != font { textView.font = font }
        textView.textColor = color
        textView.insertionPointColor = color
        textView.typingAttributes = [.font: font, .foregroundColor: color]
    }

    /// Only the text itself is clickable; the margin belongs to the overlay (drag the box).
    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return textView.frame.contains(local) ? super.hitTest(point) : nil
    }

    /// Cmd editing keys (the app has no Edit menu to route them).
    func perform(_ command: TextEditCommand) {
        switch command {
        case .copy: textView.copy(nil)
        case .cut: textView.cut(nil)
        case .paste: textView.paste(nil)
        case .selectAll: textView.selectAll(nil)
        case .undo: textView.undoManager?.undo()
        case .redo: textView.undoManager?.redo()
        }
    }

    // MARK: - NSTextViewDelegate

    func textDidChange(_ notification: Notification) {
        onAction(.textChanged(textView.string))
    }

    /// Esc commits the text and deselects the tool (plan §4.8, §9 #4).
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        onAction(.commitText)
        onAction(.command(.escape))
        return true
    }
}
