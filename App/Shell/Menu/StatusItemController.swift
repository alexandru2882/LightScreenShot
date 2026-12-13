import AppKit
import Core

/// The menu bar item and its menu (plan §4.1, B1–B13). Rebuilds the menu only when the hotkey
/// or permission state changes; menu-triggered captures wait one run-loop turn so the menu is
/// gone before the screen is frozen (B3).
final class StatusItemController: NSObject, StatusItemControlling, StatusMenuBuilder.Actions, NSMenuDelegate {
    static let SYMBOL_NAME = "camera.viewfinder"

    private let capture: any CaptureRequesting
    private let hotkey: any HotkeyService
    private let windows: any WindowPresenting
    private let permission: any ScreenPermissionChecking
    private let terminator: any AppTerminating
    private let deferrer: any Deferring
    private let statusBar: NSStatusBar
    private var statusItem: NSStatusItem?
    private var builtState: StatusMenuState?

    init(
        capture: any CaptureRequesting,
        hotkey: any HotkeyService,
        windows: any WindowPresenting,
        permission: any ScreenPermissionChecking,
        terminator: any AppTerminating = NSAppTerminator(),
        deferrer: any Deferring = MainQueueDeferrer(),
        statusBar: NSStatusBar = .system
    ) {
        self.capture = capture
        self.hotkey = hotkey
        self.windows = windows
        self.permission = permission
        self.terminator = terminator
        self.deferrer = deferrer
        self.statusBar = statusBar
    }

    /// The current menu, nil when not installed.
    var menu: NSMenu? { statusItem?.menu }
    /// The status item's button, nil when not installed.
    var statusButton: NSStatusBarButton? { statusItem?.button }

    // MARK: StatusItemControlling

    func install() {
        guard statusItem == nil else { return }
        let item = statusBar.statusItem(withLength: NSStatusItem.squareLength)
        configure(item.button)
        statusItem = item
        rebuildMenu(state: currentState)
        Log.lifecycle.info("status item installed")
    }

    func refresh() {
        guard statusItem != nil else { return }
        rebuildMenu(state: currentState)
    }

    func uninstall() {
        guard let item = statusItem else { return }
        statusBar.removeStatusItem(item)
        statusItem = nil
        builtState = nil
    }

    // MARK: NSMenuDelegate

    /// Catches permission changes made in System Settings since the last build.
    func menuNeedsUpdate(_ menu: NSMenu) {
        let state = currentState
        guard state != builtState, let item = statusItem else { return }
        builtState = state
        let fresh = StatusMenuBuilder.makeMenu(state: state, target: self)
        let items = fresh.items
        fresh.removeAllItems()
        item.menu?.removeAllItems()
        items.forEach { item.menu?.addItem($0) }
    }

    // MARK: Menu actions

    /// Sends a menu item's action to its target, as AppKit does when the item is chosen.
    func performAction(for item: NSMenuItem) {
        guard let action = item.action else { return }
        NSApp.sendAction(action, to: item.target, from: item)
    }

    @objc func takeScreenshot(_ sender: Any?) {
        let capture = self.capture
        deferrer.perform { capture.requestCapture(from: .menu) }
    }

    @objc func grantAccess(_ sender: Any?) { windows.showOnboarding() }

    @objc func showPreferences(_ sender: Any?) { windows.showPreferences() }

    @objc func showAbout(_ sender: Any?) { windows.showAbout() }

    @objc func quit(_ sender: Any?) {
        uninstall()
        terminator.terminate()
    }

    // MARK: Private

    private var currentState: StatusMenuState {
        StatusMenuState(
            shortcut: hotkey.shortcut, isHotkeyRegistered: hotkey.isRegistered,
            isPermissionGranted: permission.isGranted)
    }

    private func rebuildMenu(state: StatusMenuState) {
        let menu = StatusMenuBuilder.makeMenu(state: state, target: self)
        menu.delegate = self
        statusItem?.menu = menu
        builtState = state
    }

    private func configure(_ button: NSStatusBarButton?) {
        guard let button else {
            Log.lifecycle.error("status item has no button")
            return
        }
        let name = AppIdentity.name
        let image = NSImage(systemSymbolName: Self.SYMBOL_NAME, accessibilityDescription: name)
        image?.isTemplate = true
        button.image = image
        button.setAccessibilityLabel(name)
        button.setAccessibilityIdentifier(ShellAccessibilityID.statusItem)
    }
}
