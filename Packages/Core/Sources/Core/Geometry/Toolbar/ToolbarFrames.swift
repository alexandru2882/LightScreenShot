import CoreGraphics

/// Frames of the action (horizontal) and tools (vertical) bars, in overlay view points (plan §4.6).
public struct ToolbarFrames: Equatable, Sendable {
    public let action: CGRect
    public let tools: CGRect

    public init(action: CGRect, tools: CGRect) {
        self.action = action
        self.tools = tools
    }
}
