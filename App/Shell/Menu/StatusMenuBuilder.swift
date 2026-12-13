import AppKit

/// What the status menu depends on; the menu is rebuilt only when this changes (plan §4.1).
struct StatusMenuState: Equatable {
    let shortcut: MenuShortcut?
    let isHotkeyRegistered: Bool
    let isPermissionGranted: Bool

    /// A set shortcut the system refused: show the warning item and no key equivalent (§3.11).
    var showsShortcutWarning: Bool { shortcut != nil && !isHotkeyRegistered }
}

/// Builds the status menu (plan §4.1, B3, B6–B8, B13).
enum StatusMenuBuilder {
    /// Menu actions, implemented by `StatusItemController`.
    @objc protocol Actions {
        func takeScreenshot(_ sender: Any?)
        func grantAccess(_ sender: Any?)
        func showPreferences(_ sender: Any?)
        func showAbout(_ sender: Any?)
        func quit(_ sender: Any?)
    }

    /// Stable identifiers for tests and UI tests.
    enum ID {
        static let takeScreenshot = NSUserInterfaceItemIdentifier("statusMenu.takeScreenshot")
        static let shortcutWarning = NSUserInterfaceItemIdentifier("statusMenu.shortcutWarning")
        static let grantAccess = NSUserInterfaceItemIdentifier("statusMenu.grantAccess")
        static let preferences = NSUserInterfaceItemIdentifier("statusMenu.preferences")
        static let about = NSUserInterfaceItemIdentifier("statusMenu.about")
        static let quit = NSUserInterfaceItemIdentifier("statusMenu.quit")
    }

    static let SHORTCUT_WARNING_TITLE = "Shortcut unavailable — change in Preferences…"

    static func makeMenu(state: StatusMenuState, target: (any Actions)?, appName: String = AppIdentity.name) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        captureItems(state: state).forEach(menu.addItem)
        menu.addItem(.separator())
        menu.addItem(item("Preferences…", #selector(Actions.showPreferences(_:)), ID.preferences, key: ","))
        menu.addItem(item("About \(appName)", #selector(Actions.showAbout(_:)), ID.about))
        menu.addItem(.separator())
        menu.addItem(item("Quit \(appName)", #selector(Actions.quit(_:)), ID.quit, key: "q"))
        menu.items.forEach { $0.target = target }
        return menu
    }

    private static func captureItems(state: StatusMenuState) -> [NSMenuItem] {
        let take = item("Take screenshot", #selector(Actions.takeScreenshot(_:)), ID.takeScreenshot)
        if state.isHotkeyRegistered, let shortcut = state.shortcut {
            take.keyEquivalent = shortcut.keyEquivalent
            take.keyEquivalentModifierMask = shortcut.modifiers
        }
        var items = [take]
        if state.showsShortcutWarning {
            items.append(item(SHORTCUT_WARNING_TITLE, #selector(Actions.showPreferences(_:)), ID.shortcutWarning))
        }
        if !state.isPermissionGranted {
            items.append(item("Grant Screen Recording Access…", #selector(Actions.grantAccess(_:)), ID.grantAccess))
        }
        return items
    }

    private static func item(
        _ title: String, _ action: Selector, _ id: NSUserInterfaceItemIdentifier, key: String = ""
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.identifier = id
        item.setAccessibilityIdentifier(id.rawValue)
        return item
    }
}

/// The app's display name from the bundle (renamed only in Config/Base.xcconfig).
enum AppIdentity {
    static let FALLBACK_NAME = "LightScreenShot"

    static var name: String {
        let info = Bundle.main.infoDictionary
        return (info?["CFBundleDisplayName"] as? String) ?? (info?["CFBundleName"] as? String) ?? FALLBACK_NAME
    }
}
