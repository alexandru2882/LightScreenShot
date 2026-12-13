/// Immutable undo/redo stack (plan §4.7). One committed annotation is one step.
/// The past is trimmed to `limit` states; committing clears the future.
public struct History<State: Equatable & Sendable>: Equatable, Sendable {
    public let past: [State]
    public let present: State
    public let future: [State]
    public let limit: Int

    /// - Parameter limit: maximum undo depth; negative values are treated as 0.
    public init(_ initial: State, limit: Int = CoreConstants.MAX_UNDO_DEPTH) {
        self.init(past: [], present: initial, future: [], limit: max(limit, 0))
    }

    private init(past: [State], present: State, future: [State], limit: Int) {
        self.past = past
        self.present = present
        self.future = future
        self.limit = limit
    }

    /// Pushes `state` as the new present, clears the future and trims the past to `limit`.
    public func committing(_ state: State) -> History {
        History(past: Array((past + [present]).suffix(limit)), present: state, future: [], limit: limit)
    }

    /// Steps back one state, or nil when there is nothing to undo.
    public func undone() -> History? {
        guard let previous = past.last else { return nil }
        return History(past: Array(past.dropLast()), present: previous, future: [present] + future, limit: limit)
    }

    /// Re-applies the most recently undone state, or nil when there is nothing to redo.
    public func redone() -> History? {
        guard let next = future.first else { return nil }
        return History(past: past + [present], present: next, future: Array(future.dropFirst()), limit: limit)
    }

    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !future.isEmpty }
}
