import AppKit
import Core
import Foundation
import Testing
@testable import ScreenshotApp

/// The capture hotkey: seeding and persistence through the real KeyboardShortcuts storage
/// (each test uses its own shortcut name and removes its key afterwards), registration state
/// and recorder validation through a fake backend (plan M0, M6, C1, C6–C8).
@Suite("Hotkey", .serialized)
@MainActor
final class HotkeyTests {
    private let rawName = "AppTestsCapture\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"

    deinit {
        // Remove only the defaults key this test created through the library.
        UserDefaults.standard.removeObject(forKey: KeyboardShortcutsBackend.storageKey(forRawName: rawName))
    }

    /// A fresh backend over the same stored key, as after an app relaunch.
    private func launch() -> KeyboardShortcutsBackend {
        KeyboardShortcutsBackend(rawName: rawName)
    }

    // MARK: Seeding and persistence (C1, C8)

    @Test func defaultShortcutIsCmdShift9WhenUnset() {
        let backend = launch()
        #expect(backend.current == .cmdShift9)
        #expect(backend.current?.menuShortcut == MenuShortcut(keyEquivalent: "9", modifiers: [.command, .shift]))
    }

    @Test func persistedShortcutRoundTrips() {
        let ctrlF5 = RecordedShortcut(keyCode: KeyCode.F5, modifiers: [.control], keyEquivalent: nil, isTakenBySystem: false)
        launch().store(ctrlF5)
        let relaunched = launch()
        #expect(relaunched.current?.keyCode == KeyCode.F5)
        #expect(relaunched.current?.modifiers == [.control])
    }

    @Test func clearedShortcutStaysClearedAfterRelaunch() {
        launch().store(nil)
        #expect(launch().current == nil)
        #expect(launch().current == nil)
    }

    @Test func aKeyShortcutIsNotReseeded() {
        let cmdA = RecordedShortcut(keyCode: KeyCode.ANSI_A, modifiers: [.command], keyEquivalent: "a", isTakenBySystem: false)
        launch().store(cmdA)
        let relaunched = launch()
        #expect(relaunched.current?.keyCode == KeyCode.ANSI_A)
        #expect(relaunched.current?.modifiers == [.command])
    }

    // MARK: Registration state (§3.11)

    @Test func registrationFailureSurfacesMenuWarning() {
        let backend = FakeShortcutBackend()
        backend.registrationSucceeds = false
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        hotkey.start(onPress: {}, onChange: {})
        let state = StatusMenuState(shortcut: hotkey.shortcut, isHotkeyRegistered: hotkey.isRegistered, isPermissionGranted: true)
        let menu = StatusMenuBuilder.makeMenu(state: state, target: nil)

        #expect(hotkey.isRegistered == false)
        #expect(menu.item(withIdentifier: StatusMenuBuilder.ID.shortcutWarning) != nil)
        #expect(menu.item(withIdentifier: StatusMenuBuilder.ID.takeScreenshot)?.keyEquivalent == "")
    }

    @Test func registeredShortcutShowsNoWarning() {
        let hotkey = HotkeyController(backend: FakeShortcutBackend(), mainMenu: { nil })
        hotkey.start(onPress: {}, onChange: {})
        let state = StatusMenuState(shortcut: hotkey.shortcut, isHotkeyRegistered: hotkey.isRegistered, isPermissionGranted: true)
        #expect(StatusMenuBuilder.makeMenu(state: state, target: nil).item(withIdentifier: StatusMenuBuilder.ID.shortcutWarning) == nil)
    }

    @Test func clearedShortcutShowsNoWarningAndNoKeyEquivalent() {
        let state = StatusMenuState(shortcut: nil, isHotkeyRegistered: false, isPermissionGranted: true)
        let menu = StatusMenuBuilder.makeMenu(state: state, target: nil)
        #expect(menu.item(withIdentifier: StatusMenuBuilder.ID.shortcutWarning) == nil)
        #expect(menu.item(withIdentifier: StatusMenuBuilder.ID.takeScreenshot)?.keyEquivalent == "")
    }

    @Test func pressRunsTheHandler() {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        var presses = 0
        hotkey.start(onPress: { presses += 1 }, onChange: {})
        backend.press()
        #expect(presses == 1)
    }

    // MARK: Recorder validation (C6, C7)

    @Test(arguments: [KeyCode.ANSI_3, KeyCode.ANSI_4, KeyCode.ANSI_5])
    func systemShortcutConflictShowsInlineError(keyCode: UInt16) {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        hotkey.start(onPress: {}, onChange: {})
        backend.record(RecordedShortcut(keyCode: keyCode, modifiers: [.command, .shift], keyEquivalent: nil, isTakenBySystem: false))

        let result = hotkey.recorderDidChange()

        #expect(result == .rejected(ShortcutValidation.Reason.systemScreenshotShortcut.message))
        #expect(backend.current == .cmdShift9, "the previous shortcut is restored")
    }

    @Test func shortcutTakenBySystemIsRejectedInline() {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        hotkey.start(onPress: {}, onChange: {})
        backend.record(RecordedShortcut(keyCode: KeyCode.SPACE, modifiers: [.command], keyEquivalent: " ", isTakenBySystem: true))

        guard case .rejected(let message) = hotkey.recorderDidChange() else {
            Issue.record("expected a rejection")
            return
        }
        #expect(message == ShortcutRejection.takenBySystem.message)
        #expect(backend.current == .cmdShift9)
    }

    @Test func appMenuConflictIsRejectedInline() {
        let backend = FakeShortcutBackend()
        let mainMenu = MainMenuBuilder.makeMenu(appName: "App", target: nil)
        let hotkey = HotkeyController(backend: backend, mainMenu: { mainMenu })
        hotkey.start(onPress: {}, onChange: {})
        backend.record(RecordedShortcut(keyCode: KeyCode.ANSI_C, modifiers: [.command], keyEquivalent: "c", isTakenBySystem: false))

        #expect(hotkey.recorderDidChange() == .rejected(ShortcutRejection.usedByMenuItem("Copy").message))
        #expect(backend.current == .cmdShift9)
    }

    @Test func invalidModifiersAreRejectedInline() {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        hotkey.start(onPress: {}, onChange: {})
        backend.record(RecordedShortcut(keyCode: KeyCode.ANSI_A, modifiers: [.shift], keyEquivalent: "a", isTakenBySystem: false))

        #expect(hotkey.recorderDidChange() == .rejected(ShortcutValidation.Reason.requiresCommandOrControl.message))
    }

    @Test func validChangeIsAcceptedAndRefreshesTheMenu() {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        var changes = 0
        hotkey.start(onPress: {}, onChange: { changes += 1 })
        let ctrlF5 = RecordedShortcut(keyCode: KeyCode.F5, modifiers: [.control], keyEquivalent: nil, isTakenBySystem: false)
        backend.record(ctrlF5)

        #expect(hotkey.recorderDidChange() == .accepted)
        #expect(changes == 1)
        #expect(backend.stored.isEmpty, "nothing is reverted")
    }

    @Test func acceptedButRefusedBySystemReportsUnavailable() {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        hotkey.start(onPress: {}, onChange: {})
        backend.registrationSucceeds = false
        backend.record(RecordedShortcut(keyCode: KeyCode.F6, modifiers: [.command], keyEquivalent: nil, isTakenBySystem: false))

        #expect(hotkey.recorderDidChange() == .unavailable)
    }

    @Test func clearingIsAcceptedAndRefreshesTheMenu() {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        var changes = 0
        hotkey.start(onPress: {}, onChange: { changes += 1 })
        backend.record(nil)

        #expect(hotkey.recorderDidChange() == .cleared)
        #expect(changes == 1)
        #expect(hotkey.shortcut == nil)
    }

    @Test func rejectionAfterClearRestoresNoShortcut() {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        hotkey.start(onPress: {}, onChange: {})
        backend.record(nil)
        _ = hotkey.recorderDidChange()
        backend.record(RecordedShortcut(keyCode: KeyCode.ANSI_3, modifiers: [.command, .shift], keyEquivalent: "3", isTakenBySystem: false))

        _ = hotkey.recorderDidChange()

        #expect(backend.current == nil)
    }

    @Test func reassertReRegistersAndRefreshesTheMenu() {
        let backend = FakeShortcutBackend()
        let hotkey = HotkeyController(backend: backend, mainMenu: { nil })
        var changes = 0
        hotkey.start(onPress: {}, onChange: { changes += 1 })
        hotkey.reassert()
        #expect(backend.reassertCount == 1)
        #expect(changes == 1)
    }
}
