import AppKit

/// Borderless, non-activating panel covering one screen at screen-saver level (plan §4.3, D4, NR-13).
/// Joins every Space and full-screen apps without switching Spaces; can become key for keyboard input
/// while another app stays active.
final class OverlayPanel: NSPanel {
    init(frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = true
        backgroundColor = .black
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        acceptsMouseMovedEvents = true
        // No isFloatingPanel: setting it resets the level to .floating (below full-screen content).
        setFrame(frame, display: false)   // covers the menu bar and notch area
        level = .screenSaver               // set last; OverlayWindowTests asserts the final level
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
