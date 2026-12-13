import CoreGraphics

/// Export actions (plan §4.9). Share is the optional toolbar button (G15).
public enum ExportKind: Equatable, Sendable, CaseIterable {
    case copy, save, print, share
}

/// Every input of an overlay session. Positions are overlay view points (y-up) of the screen
/// the gesture started on; drags and mouse-up are delivered to that screen's view by AppKit.
public enum EditorAction: Equatable, Sendable {
    case mouseDown(displayID: CGDirectDisplayID, point: CGPoint, clickCount: Int)
    case mouseDragged(CGPoint)
    case mouseUp(CGPoint)
    /// A keyboard command from `KeyCommandMap` (Esc, Cmd+C/S/P/X/A/F/Z, Cmd+±, arrows, removed keys).
    /// Toolbar Copy/Save/Print/Close buttons send these too.
    case command(OverlayCommand)
    /// Toolbar export button (Share has no keyboard command). Commits open text, deselects the tool and
    /// emits `.export`, or beeps without a non-empty selection (F17).
    case export(ExportKind)
    /// Toolbar tool button; selecting the active tool again deselects it (report §4.4).
    case selectTool(Tool)
    case setColor(RGBAColor)
    /// Scroll wheel `scrollingDeltaY`: font size when over the open text box, else line width (F14).
    case scroll(deltaY: CGFloat, overTextBox: Bool)
    /// Toolbar text-size control.
    case adjustFontSize(by: CGFloat)
    /// Toolbar Undo: with open text it discards the box only (plan §4.7).
    case undoButton
    case textChanged(String)
    case moveTextBox(by: CGVector)
    case commitText
    /// The overlay of `displayID` became key (mouse entered it).
    case activateDisplay(CGDirectDisplayID)
    /// Drops the selection and any gesture in progress.
    case clear
}

/// Side effects the coordinator performs after assigning the new state.
public enum EditorEffect: Equatable, Sendable {
    case cancelSession
    case beep
    case export(ExportKind)
}

public struct EditorTransition: Equatable, Sendable {
    public let state: EditorState
    public let effect: EditorEffect?

    public init(_ state: EditorState, effect: EditorEffect? = nil) {
        self.state = state
        self.effect = effect
    }
}
