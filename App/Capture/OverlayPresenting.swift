import Core
import CoreGraphics

/// Session-wide display choices read from the preferences when a session starts.
struct OverlayOptions: Equatable, Sendable {
    /// Share is compiled out with `-D NO_SHARE` (plan §4.9.8, §10 #3).
    #if NO_SHARE
    static let isShareCompiledIn = false
    #else
    static let isShareCompiledIn = true
    #endif

    /// The size badge shows points instead of pixels ("Save at 1x", plan §4.4).
    let saveAt1x: Bool
    /// The optional Share… button on the action bar (G15).
    let showsShareButton: Bool

    init(saveAt1x: Bool, showShareButton: Bool) {
        self.saveAt1x = saveAt1x
        self.showsShareButton = showShareButton && Self.isShareCompiledIn
    }
}

/// The overlay UI of one capture session as the coordinator sees it (plan §4.3).
///
/// Implemented by `OverlayController` (App/Overlay); tests use a recording fake. A new presenter is
/// made for every session, so overlays always match the current screens (E6).
protocol OverlayPresenting: AnyObject {
    /// Shows one overlay per capture in `state` and reports user input through `onAction`.
    func show(_ state: EditorState, options: OverlayOptions, onAction: @escaping (EditorAction) -> Void)
    /// Renders a new editor state (selection, annotations, toolbars, text editor, cursor).
    func update(_ state: EditorState)
    /// Closes every panel before returning; tears down the text editor, closes the colour panel
    /// (restoring its level) and makes the cursor visible (plan §3.8 invariant).
    func close()
    /// The Share button's frame in global Cocoa screen coordinates, nil when it is not shown.
    var shareAnchor: CGRect? { get }
}
