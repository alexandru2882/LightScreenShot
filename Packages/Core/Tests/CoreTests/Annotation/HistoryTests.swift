import Testing
@testable import Core

@Suite struct HistoryTests {
    @Test func undoRemovesLast() throws {
        let history = History(0).committing(1).committing(2)
        let undone = try #require(history.undone())
        #expect(undone.present == 1)
        #expect(undone.past == [0])
        #expect(undone.future == [2])
        #expect(history.present == 2)  // original untouched
    }

    @Test func undoOnEmptyIsNil() {
        let history = History("start")
        #expect(history.undone() == nil)
        #expect(history.redone() == nil)
        #expect(!history.canUndo)
        #expect(!history.canRedo)
    }

    @Test func redoClearedOnCommit() throws {
        let undone = try #require(History(0).committing(1).committing(2).undone())
        #expect(undone.canRedo)
        let committed = undone.committing(3)
        #expect(!committed.canRedo)
        #expect(committed.future.isEmpty)
        #expect(committed.past == [0, 1])
        #expect(committed.present == 3)
    }

    @Test func depthCappedAt100() {
        let history = (1...150).reduce(History(0)) { $0.committing($1) }
        #expect(history.limit == CoreConstants.MAX_UNDO_DEPTH)
        #expect(history.past.count == 100)
        #expect(history.past.first == 50)
        var current: History<Int>? = history
        var undoCount = 0
        while let next = current?.undone() {
            current = next
            undoCount += 1
        }
        #expect(undoCount == 100)
        #expect(current?.present == 50)
    }

    @Test func redoRestoresUndoneState() throws {
        let history = History(0).committing(1)
        let undone = try #require(history.undone())
        let redone = try #require(undone.redone())
        #expect(redone == history)
        #expect(redone.canUndo)
        #expect(!redone.canRedo)
    }

    @Test func customLimitIsRespectedAndNegativeLimitClampsToZero() {
        let small = History(0, limit: 2).committing(1).committing(2).committing(3)
        #expect(small.past == [1, 2])
        let none = History(0, limit: -5).committing(1)
        #expect(none.limit == 0)
        #expect(none.past.isEmpty)
        #expect(none.present == 1)
        #expect(!none.canUndo)
    }
}
