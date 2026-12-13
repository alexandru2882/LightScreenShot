import CoreGraphics
import Foundation
import Testing
@testable import Core

@Suite struct AnnotationTests {
    private let style = AnnotationFixtures.style(width: 4)

    @Test func emptyFreehandHasNullBounds() {
        let annotation = AnnotationFixtures.make(.marker(FreehandShape(points: [], style: style)))
        #expect(annotation.bounds.isNull)
    }

    @Test func lineBoundsIncludeHalfWidth() {
        let annotation = AnnotationFixtures.make(.line(SegmentShape(start: CGPoint(x: 30, y: 10), end: CGPoint(x: 10, y: 30), style: style)))
        #expect(annotation.bounds == CGRect(x: 8, y: 8, width: 24, height: 24))
    }

    @Test func arrowBoundsIncludeHead() {
        let annotation = AnnotationFixtures.make(.arrow(SegmentShape(start: CGPoint(x: 100, y: 100), end: CGPoint(x: 100, y: 105), style: style)))
        // L = 31 > length 5: the head reaches past the tail.
        #expect(annotation.bounds.maxY >= 100 + 5 - 1)
        #expect(annotation.bounds.minY <= 105 - 31 * cos(CGFloat.pi / 16) + 1e-9)
    }

    @Test func boxBoundsIncludeHalfWidth() {
        let rect = CGRect(x: 10, y: 10, width: 20, height: 30)
        let expected = CGRect(x: 8, y: 8, width: 24, height: 34)
        #expect(AnnotationFixtures.make(.rectangle(BoxShape(rect: rect, style: style))).bounds == expected)
        #expect(AnnotationFixtures.make(.ellipse(BoxShape(rect: rect, style: style))).bounds == expected)
    }

    @Test func textBoundsStartAtOriginAndGrowWithFontAndLines() {
        let small = AnnotationFixtures.make(.text(TextShape(origin: CGPoint(x: 5, y: 6), string: "Hello", fontSize: 12, color: .defaultRed)))
        let large = AnnotationFixtures.make(.text(TextShape(origin: CGPoint(x: 5, y: 6), string: "Hello", fontSize: 48, color: .defaultRed)))
        let twoLines = AnnotationFixtures.make(.text(TextShape(origin: CGPoint(x: 5, y: 6), string: "Hello\nWorld", fontSize: 12, color: .defaultRed)))
        #expect(small.bounds.origin == CGPoint(x: 5, y: 6))
        #expect(small.bounds.width > 0)
        #expect(large.bounds.width > small.bounds.width * 3)
        #expect(twoLines.bounds.height > small.bounds.height * 1.5)
        let empty = AnnotationFixtures.make(.text(TextShape(origin: CGPoint(x: 5, y: 6), string: "", fontSize: 12, color: .defaultRed)))
        #expect(empty.bounds.size == .zero)
    }

    @Test func draftReturnsNilWithoutPoints() {
        for tool in Tool.allCases {
            #expect(Annotation.draft(tool: tool, points: [], style: style, fontSize: 24, displayID: 1) == nil)
        }
    }

    @Test func draftSegmentUsesFirstAndLastPoint() {
        let points = [CGPoint(x: 1, y: 2), CGPoint(x: 5, y: 5), CGPoint(x: 9, y: 8)]
        let line = Annotation.draft(tool: .line, points: points, style: style, fontSize: 24, displayID: 1)
        let arrow = Annotation.draft(tool: .arrow, points: points, style: style, fontSize: 24, displayID: 1)
        let segment = SegmentShape(start: CGPoint(x: 1, y: 2), end: CGPoint(x: 9, y: 8), style: style)
        #expect(line?.kind == .line(segment))
        #expect(arrow?.kind == .arrow(segment))
    }

    @Test func draftTextUsesFirstPointColorAndClampedFontSize() {
        let draft = Annotation.draft(tool: .text, points: [CGPoint(x: 3, y: 4)], style: style, fontSize: 500, displayID: 2, text: "Hi")
        #expect(draft?.kind == .text(TextShape(origin: CGPoint(x: 3, y: 4), string: "Hi", fontSize: 250, color: style.color)))
    }

    @Test func draftUsesGivenID() {
        let id = UUID()
        let draft = Annotation.draft(tool: .pencil, points: [.zero], style: style, fontSize: 24, displayID: 1, id: id)
        #expect(draft?.id == id)
    }

    @Test func freehandNeedsTwoPointsToCommit() {
        let one = Annotation.draft(tool: .pencil, points: [.zero], style: style, fontSize: 24, displayID: 1)
        let two = Annotation.draft(tool: .marker, points: [.zero, CGPoint(x: 1, y: 0)], style: style, fontSize: 24, displayID: 1)
        #expect(one?.isCommittable == false)
        #expect(two?.isCommittable == true)
    }

    @Test func shapesUnderOnePointAreDiscarded() {
        let tiny = [CGPoint(x: 10, y: 10), CGPoint(x: 10.5, y: 10.9)]
        let enough = [CGPoint(x: 10, y: 10), CGPoint(x: 10.2, y: 11)]
        for tool in [Tool.line, .arrow, .rectangle, .ellipse] {
            #expect(Annotation.draft(tool: tool, points: tiny, style: style, fontSize: 24, displayID: 1)?.isCommittable == false)
            #expect(Annotation.draft(tool: tool, points: enough, style: style, fontSize: 24, displayID: 1)?.isCommittable == true)
        }
    }

    @Test func blankTextIsNotCommittable() {
        let blank = Annotation.draft(tool: .text, points: [.zero], style: style, fontSize: 24, displayID: 1, text: " \n\t")
        let text = Annotation.draft(tool: .text, points: [.zero], style: style, fontSize: 24, displayID: 1, text: "a")
        #expect(blank?.isCommittable == false)
        #expect(text?.isCommittable == true)
    }
}
