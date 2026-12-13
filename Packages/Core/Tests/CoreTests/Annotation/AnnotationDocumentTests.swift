import CoreGraphics
import Foundation
import Testing
@testable import Core

@Suite struct AnnotationDocumentTests {
    private let line = AnnotationFixtures.make(
        .line(SegmentShape(start: .zero, end: CGPoint(x: 10, y: 10), style: AnnotationFixtures.style()))
    )

    @Test func appendReturnsNewDocument() {
        let document = AnnotationDocument.empty
        let appended = document.appending(line)
        #expect(document.items.isEmpty)
        #expect(appended.items == [line])
        #expect(appended != document)
    }

    @Test func replacingSwapsItemWithSameIDKeepingOrder() {
        let other = AnnotationFixtures.make(
            .rectangle(BoxShape(rect: CGRect(x: 0, y: 0, width: 5, height: 5), style: AnnotationFixtures.style()))
        )
        let document = AnnotationDocument.empty.appending(line).appending(other)
        let replacement = Annotation(
            id: line.id, displayID: line.displayID,
            kind: .arrow(SegmentShape(start: .zero, end: CGPoint(x: 50, y: 0), style: AnnotationFixtures.style()))
        )
        let replaced = document.replacing(line.id, with: replacement)
        #expect(replaced.items == [replacement, other])
        #expect(document.items == [line, other])
    }

    @Test func replacingUnknownIDReturnsEqualDocument() {
        let document = AnnotationDocument.empty.appending(line)
        #expect(document.replacing(UUID(), with: line) == document)
    }

    @Test func filteredKeepsOnlyItemsOfDisplay() {
        let onSecond = AnnotationFixtures.make(
            .line(SegmentShape(start: .zero, end: CGPoint(x: 1, y: 1), style: AnnotationFixtures.style())),
            displayID: 2
        )
        let document = AnnotationDocument(items: [line, onSecond])
        #expect(document.filtered(displayID: 2).items == [onSecond])
        #expect(document.filtered(displayID: 1).items == [line])
        #expect(document.filtered(displayID: 9) == .empty)
    }

    @Test func historyOfDocumentsUndoesAppend() throws {
        let history = History(AnnotationDocument.empty).committing(AnnotationDocument.empty.appending(line))
        let undone = try #require(history.undone())
        #expect(undone.present == .empty)
    }
}
