import AppKit

/// A borderless SF Symbol button that runs a closure. Standard `NSButton` tracking fires only when
/// press and release are on the same button (NR-5).
final class ToolbarButton: NSButton {
    private let handler: () -> Void

    init(symbol: String, tooltip: String, identifier: String, frame: CGRect, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(frame: frame)
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)
        imagePosition = .imageOnly
        isBordered = false
        bezelStyle = .regularSquare
        toolTip = tooltip
        contentTintColor = .white
        setAccessibilityIdentifier(identifier)
        setAccessibilityLabel(tooltip)
        target = self
        action = #selector(fire)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Highlight for the active tool.
    var isActive: Bool = false {
        didSet {
            state = isActive ? .on : .off
            contentTintColor = isActive ? .controlAccentColor : .white
        }
    }

    @objc private func fire() {
        handler()
    }
}

/// HUD background shared by both bars.
enum ToolbarBackground {
    static let CORNER_RADIUS: CGFloat = 6

    static func configure(_ view: NSVisualEffectView) {
        view.material = .hudWindow
        view.blendingMode = .withinWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = CORNER_RADIUS
        view.layer?.masksToBounds = true
    }
}
