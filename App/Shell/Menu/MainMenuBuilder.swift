import AppKit

/// The never-visible main menu of the accessory app (plan B10): App, Edit and Window menus so
/// Cmd+Q/W/C/V/X/A work in Preferences text fields. No dead items.
enum MainMenuBuilder {
    /// Target for About and Preferences; Edit and Window items go to the first responder.
    @objc protocol Actions {
        func showAboutFromMainMenu(_ sender: Any?)
        func showPreferencesFromMainMenu(_ sender: Any?)
    }

    static func makeMenu(appName: String, target: (any Actions)?) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(submenuItem(appName, items: appItems(appName: appName, target: target)))
        menu.addItem(submenuItem("Edit", items: editItems()))
        menu.addItem(submenuItem("Window", items: windowItems()))
        return menu
    }

    private static func submenuItem(_ title: String, items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: title)
        items.forEach(submenu.addItem)
        item.submenu = submenu
        return item
    }

    private static func appItems(appName: String, target: (any Actions)?) -> [NSMenuItem] {
        let about = NSMenuItem(
            title: "About \(appName)", action: #selector(Actions.showAboutFromMainMenu(_:)), keyEquivalent: "")
        let preferences = NSMenuItem(
            title: "Preferences…", action: #selector(Actions.showPreferencesFromMainMenu(_:)), keyEquivalent: ",")
        [about, preferences].forEach { $0.target = target }
        let quit = NSMenuItem(
            title: "Quit \(appName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return [about, preferences, .separator(), quit]
    }

    private static func editItems() -> [NSMenuItem] {
        let redo = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        return [
            NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"),
            redo,
            .separator(),
            NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"),
            NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
        ]
    }

    private static func windowItems() -> [NSMenuItem] {
        [
            NSMenuItem(title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"),
            NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"),
        ]
    }
}
