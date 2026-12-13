import Foundation

/// Outcome of a change made in the shortcut recorder.
enum ShortcutChangeResult: Equatable, Sendable {
    /// Kept and registered.
    case accepted
    /// The user removed the shortcut; capture stays available from the menu (C8).
    case cleared
    /// Not kept; the previous shortcut was restored. The message is shown inline (C7).
    case rejected(String)
    /// Kept, but the system refused to register it (Preferences warning, §3.11).
    case unavailable
}

/// The hotkey as Preferences and onboarding see it: a `HotkeyService` that also validates
/// recorder changes and can re-register after a window closes (NR-1).
///
/// Narrower Shell protocol on top of the `HotkeyService` seam; `HotkeyController` implements both.
protocol CaptureShortcutEditing: HotkeyService {
    /// Call after the recorder stored a new value. Validates it and reverts a rejected one.
    func recorderDidChange() -> ShortcutChangeResult
    /// Makes sure the hotkey is enabled and registered again (after any Preferences close path).
    func reassert()
}

/// Storage and registration of the capture shortcut. Real: `KeyboardShortcutsBackend`.
protocol CaptureShortcutBackend: AnyObject {
    /// The stored shortcut, nil when cleared.
    var current: RecordedShortcut? { get }
    /// True when the shortcut is set, listened to and accepted by the system.
    var isRegistered: Bool { get }
    /// Replaces the stored shortcut (used to revert a rejected recording).
    func store(_ shortcut: RecordedShortcut?)
    /// Starts calling `onPress` for every press of the stored shortcut.
    func listen(onPress: @escaping @MainActor () -> Void)
    /// Re-enables and re-registers the shortcut.
    func reassert()
}
