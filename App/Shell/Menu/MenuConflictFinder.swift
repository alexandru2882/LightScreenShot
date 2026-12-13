import AppKit

/// Finds the menu item (searching submenus) that already uses a key equivalent (plan C7).
enum MenuConflictFinder {
    private static let RELEVANT_MODIFIERS: NSEvent.ModifierFlags = [.command, .shift, .option, .control]

    static func item(matching shortcut: MenuShortcut, in menu: NSMenu?) -> NSMenuItem? {
        guard let menu else { return nil }
        let key = shortcut.keyEquivalent.lowercased()
        let modifiers = shortcut.modifiers.intersection(RELEVANT_MODIFIERS)
        for item in menu.items {
            if matches(item, key: key, modifiers: modifiers) { return item }
            if let found = self.item(matching: shortcut, in: item.submenu) { return found }
        }
        return nil
    }

    private static func matches(_ item: NSMenuItem, key: String, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard !item.keyEquivalent.isEmpty else { return false }
        var itemModifiers = item.keyEquivalentModifierMask.intersection(RELEVANT_MODIFIERS)
        // An upper-case key equivalent implies Shift.
        if item.keyEquivalent != item.keyEquivalent.lowercased() {
            itemModifiers.insert(.shift)
        }
        return item.keyEquivalent.lowercased() == key && itemModifiers == modifiers
    }
}
