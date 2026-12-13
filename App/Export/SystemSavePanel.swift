import AppKit
import Core
import UniformTypeIdentifiers

/// The real `NSSavePanel` (plan §4.9.6). `directoryURL` is never forced, so the panel's own
/// last-folder memory applies (works sandboxed through the powerbox, no bookmark needed).
struct SystemSavePanel: SavePanelPresenting {
    func chooseDestination(suggestedName: String, kind: StoredImageFormat) async -> SaveDestination? {
        let panel = NSSavePanel()
        SavePanelConfiguration.apply(to: panel, suggestedName: suggestedName, kind: kind)
        let accessory = SaveFormatAccessory(panel: panel, kind: kind)
        panel.accessoryView = accessory.view
        NSApp.activate()
        let response = await withCheckedContinuation { continuation in
            panel.begin { continuation.resume(returning: $0) }
        }
        guard response == .OK, let url = panel.url else { return nil }
        return SaveDestination(url: url, kind: accessory.kind)
    }
}

/// Pure panel setup, separate from showing it so tests can check it.
enum SavePanelConfiguration {
    /// Lets AppKit restore this panel's own state (folder, size) between saves.
    static let PANEL_IDENTIFIER = NSUserInterfaceItemIdentifier("export.savePanel")
    /// Extensions treated as ours when swapping the format.
    private static let KNOWN_EXTENSIONS: Set<String> = ["png", "jpg", "jpeg"]

    static func apply(to panel: NSSavePanel, suggestedName: String, kind: StoredImageFormat) {
        panel.identifier = PANEL_IDENTIFIER
        panel.nameFieldStringValue = suggestedName
        panel.allowedContentTypes = [contentType(for: kind)]
        panel.canCreateDirectories = true
    }

    static func contentType(for kind: StoredImageFormat) -> UTType {
        format(for: kind).utType
    }

    /// `name` with its image extension replaced by (or extended with) the one for `kind`.
    static func name(_ name: String, withExtensionFor kind: StoredImageFormat) -> String {
        guard !name.isEmpty else { return name }
        let path = name as NSString
        let hasKnownExtension = KNOWN_EXTENSIONS.contains(path.pathExtension.lowercased())
        let base = hasKnownExtension ? path.deletingPathExtension : name
        return "\(base).\(format(for: kind).fileExtension)"
    }

    /// Quality is irrelevant for type and extension.
    private static func format(for kind: StoredImageFormat) -> ImageFormat {
        kind.imageFormat(jpegQuality: ImageFormat.DEFAULT_JPEG_QUALITY)
    }
}

/// The PNG/JPEG popup in the save panel: switches the format for this save only (plan §4.9.6).
final class SaveFormatAccessory: NSObject {
    private static let LABEL = "Format:"
    private static let TITLES: [StoredImageFormat: String] = [.png: "PNG", .jpeg: "JPEG"]
    private static let SPACING: CGFloat = 8
    private static let INSETS = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)

    let view: NSView
    let popUp: NSPopUpButton
    private(set) var kind: StoredImageFormat
    private weak var panel: NSSavePanel?

    init(panel: NSSavePanel, kind: StoredImageFormat) {
        self.panel = panel
        self.kind = kind
        popUp = NSPopUpButton(frame: .zero, pullsDown: false)
        popUp.addItems(withTitles: StoredImageFormat.allCases.map { Self.TITLES[$0] ?? $0.rawValue })
        popUp.setAccessibilityIdentifier("export.savePanel.format")
        let stack = NSStackView(views: [NSTextField(labelWithString: Self.LABEL), popUp])
        stack.spacing = Self.SPACING
        stack.edgeInsets = Self.INSETS
        stack.layoutSubtreeIfNeeded()
        stack.setFrameSize(stack.fittingSize)
        view = stack
        super.init()
        popUp.target = self
        popUp.action = #selector(popUpChanged(_:))
        selectItem(for: kind)
    }

    /// Applies `kind` to the panel: allowed type and the name's extension.
    func select(_ kind: StoredImageFormat) {
        self.kind = kind
        selectItem(for: kind)
        guard let panel else { return }
        panel.allowedContentTypes = [SavePanelConfiguration.contentType(for: kind)]
        panel.nameFieldStringValue = SavePanelConfiguration.name(panel.nameFieldStringValue, withExtensionFor: kind)
    }

    @objc private func popUpChanged(_ sender: NSPopUpButton) {
        let cases = StoredImageFormat.allCases
        guard cases.indices.contains(sender.indexOfSelectedItem) else { return }
        select(cases[sender.indexOfSelectedItem])
    }

    private func selectItem(for kind: StoredImageFormat) {
        popUp.selectItem(at: StoredImageFormat.allCases.firstIndex(of: kind) ?? 0)
    }
}
