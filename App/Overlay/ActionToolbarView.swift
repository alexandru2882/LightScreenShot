import AppKit
import Core

/// The horizontal action bar (plan §4.6): Share (optional), Print, Copy, Save, Close.
final class ActionToolbarView: NSVisualEffectView {
    enum Item: CaseIterable {
        case share, print, copy, save, close

        var symbol: String {
            switch self {
            case .share: "square.and.arrow.up"
            case .print: "printer"
            case .copy: "doc.on.doc"
            case .save: "square.and.arrow.down"
            case .close: "xmark"
            }
        }

        var tooltip: String {
            switch self {
            case .share: "Share…"
            case .print: "Print (⌘P)"
            case .copy: "Copy (⌘C)"
            case .save: "Save (⌘S)"
            case .close: "Close (⌘X)"
            }
        }

        var identifier: String { "overlay.action.\(self)" }

        var action: EditorAction {
            switch self {
            case .share: .export(.share)
            case .print: .command(.print)
            case .copy: .command(.copy)
            case .save: .command(.save)
            case .close: .command(.close)
            }
        }
    }

    /// Button pitch and bar height (report §4.3).
    static let PITCH: CGFloat = 30
    static let HEIGHT: CGFloat = 29

    private let buttons: [Item: ToolbarButton]
    private let items: [Item]

    init(showsShare: Bool, onAction: @escaping (EditorAction) -> Void) {
        let items = Item.allCases.filter { showsShare || $0 != .share }
        self.items = items
        var made: [Item: ToolbarButton] = [:]
        for (index, item) in items.enumerated() {
            let frame = CGRect(x: CGFloat(index) * Self.PITCH, y: 0, width: Self.PITCH, height: Self.HEIGHT)
            made[item] = ToolbarButton(
                symbol: item.symbol, tooltip: item.tooltip, identifier: item.identifier, frame: frame
            ) { onAction(item.action) }
        }
        buttons = made
        super.init(frame: CGRect(origin: .zero, size: Self.size(itemCount: items.count)))
        ToolbarBackground.configure(self)
        setAccessibilityIdentifier("overlay.actionBar")
        items.compactMap { made[$0] }.forEach(addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    static func size(itemCount: Int) -> CGSize {
        CGSize(width: CGFloat(itemCount) * PITCH, height: HEIGHT)
    }

    var size: CGSize { Self.size(itemCount: items.count) }

    func button(_ item: Item) -> NSButton? { buttons[item] }

    /// Accessibility identifiers in visual order.
    var buttonIdentifiers: [String] { items.map(\.identifier) }
}
