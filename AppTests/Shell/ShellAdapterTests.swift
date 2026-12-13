import AppKit
import Core
import ServiceManagement
import Testing
@testable import ScreenshotApp

/// Pure helpers and thin adapters of the Shell.
@Suite("Shell adapters")
@MainActor
struct ShellAdapterTests {
    @Test func modifiersRoundTripThroughAppKitFlags() {
        let all: KeyModifiers = [.command, .shift, .option, .control]
        #expect(KeyModifiers(all.eventModifierFlags) == all)
        #expect(KeyModifiers([.command, .shift]).eventModifierFlags == [.command, .shift])
        #expect(KeyModifiers(NSEvent.ModifierFlags([.function, .capsLock])) == [.function])
    }

    @Test func menuShortcutDisplayUsesStandardSymbolOrder() {
        #expect(MenuShortcut(keyEquivalent: "9", modifiers: [.command, .shift]).displayString == "⇧⌘9")
        #expect(MenuShortcut(keyEquivalent: "k", modifiers: [.control, .option, .shift, .command]).displayString == "⌃⌥⇧⌘K")
    }

    @Test func recordedShortcutWithoutKeyEquivalentHasNoMenuShortcut() {
        let f5 = RecordedShortcut(keyCode: KeyCode.F5, modifiers: [.control], keyEquivalent: nil, isTakenBySystem: false)
        #expect(f5.menuShortcut == nil)
        #expect(RecordedShortcut.cmdShift9.menuShortcut == MenuShortcut(keyEquivalent: "9", modifiers: [.command, .shift]))
    }

    @Test func rulesCheckValidatorThenSystemThenMenu() {
        let cmdShift3 = RecordedShortcut(keyCode: KeyCode.ANSI_3, modifiers: [.command, .shift], keyEquivalent: "3", isTakenBySystem: true)
        #expect(ShortcutRules.evaluate(cmdShift3, conflictingMenuItemTitle: "X", macOSMajorVersion: 15)
            == .rejected(.invalid(.systemScreenshotShortcut)))
        let taken = RecordedShortcut(keyCode: KeyCode.SPACE, modifiers: [.command], keyEquivalent: " ", isTakenBySystem: true)
        #expect(ShortcutRules.evaluate(taken, conflictingMenuItemTitle: "X", macOSMajorVersion: 15) == .rejected(.takenBySystem))
        #expect(ShortcutRules.evaluate(.cmdShift9, conflictingMenuItemTitle: "Copy", macOSMajorVersion: 15)
            == .rejected(.usedByMenuItem("Copy")))
        #expect(ShortcutRules.evaluate(.cmdShift9, conflictingMenuItemTitle: nil, macOSMajorVersion: 15) == .accepted)
    }

    @Test func optionOnlySpaceDependsOnMacOSVersion() {
        let optionSpace = RecordedShortcut(keyCode: KeyCode.SPACE, modifiers: [.option], keyEquivalent: " ", isTakenBySystem: false)
        #expect(ShortcutRules.evaluate(optionSpace, conflictingMenuItemTitle: nil, macOSMajorVersion: 14) == .accepted)
        #expect(ShortcutRules.evaluate(optionSpace, conflictingMenuItemTitle: nil, macOSMajorVersion: 15)
            == .rejected(.invalid(.optionOnlyUnsupported)))
    }

    @Test func menuConflictFinderSearchesSubmenusAndIgnoresOtherModifiers() {
        let menu = MainMenuBuilder.makeMenu(appName: "App", target: nil)
        #expect(MenuConflictFinder.item(matching: MenuShortcut(keyEquivalent: "v", modifiers: .command), in: menu)?.title == "Paste")
        #expect(MenuConflictFinder.item(matching: MenuShortcut(keyEquivalent: "v", modifiers: [.command, .control]), in: menu) == nil)
        #expect(MenuConflictFinder.item(matching: MenuShortcut(keyEquivalent: "V", modifiers: .command), in: menu)?.title == "Paste")
        #expect(MenuConflictFinder.item(matching: MenuShortcut(keyEquivalent: "v", modifiers: .command), in: nil) == nil)
    }

    @Test func mainMenuHasAppEditAndWindowMenus() {
        let menu = MainMenuBuilder.makeMenu(appName: "App", target: nil)
        #expect(menu.items.map(\.title) == ["App", "Edit", "Window"])
        #expect(MenuConflictFinder.item(matching: MenuShortcut(keyEquivalent: "w", modifiers: .command), in: menu)?.action
            == #selector(NSWindow.performClose(_:)))
        #expect(MenuConflictFinder.item(matching: MenuShortcut(keyEquivalent: "q", modifiers: .command), in: menu)?.action
            == #selector(NSApplication.terminate(_:)))
    }

    @Test(arguments: [
        (SMAppService.Status.enabled, LaunchAtLoginStatus.enabled),
        (.notRegistered, .notRegistered),
        (.requiresApproval, .requiresApproval),
        (.notFound, .notFound),
    ])
    func loginServiceStatusMapsOneToOne(status: SMAppService.Status, expected: LaunchAtLoginStatus) {
        #expect(LaunchAtLoginService.map(status) == expected)
    }

    @Test func permissionServiceAnswersWithoutPrompting() {
        // Preflight only; never calls request() here, which could show the system prompt.
        _ = PermissionService().isGranted
    }
}
