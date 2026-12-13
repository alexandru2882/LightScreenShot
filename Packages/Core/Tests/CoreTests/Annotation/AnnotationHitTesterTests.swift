import CoreGraphics
import Foundation
import Testing
@testable import Core

@Suite struct AnnotationHitTesterTests {
    private let style = AnnotationFixtures.style(width: 4)

    private func document(_ kinds: [AnnotationKind]) -> AnnotationDocument {
        AnnotationDocument(items: kinds.map { AnnotationFixtures.make($0) })
    }

    @Test func emptyDocumentHitsNothing() {
        #expect(AnnotationHitTester.hit(CGPoint(x: 1, y: 1), in: .empty, tolerance: 5) == nil)
    }

    @Test func lineHitWithinToleranceOnly() {
        let doc = document([.line(SegmentShape(start: CGPoint(x: 0, y: 50), end: CGPoint(x: 100, y: 50), style: style))])
        let id = doc.items[0].id
        #expect(AnnotationHitTester.hit(CGPoint(x: 50, y: 50), in: doc, tolerance: 0) == id)
        #expect(AnnotationHitTester.hit(CGPoint(x: 50, y: 55), in: doc, tolerance: 4) == id)
        #expect(AnnotationHitTester.hit(CGPoint(x: 50, y: 55), in: doc, tolerance: 1) == nil)
    }

    @Test func rectangleHitsOutlineNotInterior() {
        let doc = document([.rectangle(BoxShape(rect: CGRect(x: 10, y: 10, width: 80, height: 80), style: style))])
        #expect(AnnotationHitTester.hit(CGPoint(x: 10, y: 50), in: doc, tolerance: 2) == doc.items[0].id)
        #expect(AnnotationHitTester.hit(CGPoint(x: 50, y: 50), in: doc, tolerance: 2) == nil)
    }

    @Test func ellipseHitsOutline() {
        let doc = document([.ellipse(BoxShape(rect: CGRect(x: 0, y: 0, width: 100, height: 100), style: style))])
        #expect(AnnotationHitTester.hit(CGPoint(x: 100, y: 50), in: doc, tolerance: 2) == doc.items[0].id)
        #expect(AnnotationHitTester.hit(CGPoint(x: 50, y: 50), in: doc, tolerance: 2) == nil)
    }

    @Test func arrowHitsHeadAndShaft() {
        let doc = document([.arrow(SegmentShape(start: CGPoint(x: 0, y: 50), end: CGPoint(x: 150, y: 50), style: style))])
        let id = doc.items[0].id
        #expect(AnnotationHitTester.hit(CGPoint(x: 140, y: 51), in: doc, tolerance: 0) == id)  // head
        #expect(AnnotationHitTester.hit(CGPoint(x: 30, y: 50), in: doc, tolerance: 0) == id)  // shaft
        #expect(AnnotationHitTester.hit(CGPoint(x: 30, y: 80), in: doc, tolerance: 2) == nil)
    }

    @Test func freehandHitsAlongPathIncludingSinglePoint() {
        let doc = document([
            .pencil(FreehandShape(points: [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 100)], style: style)),
            .marker(FreehandShape(points: [CGPoint(x: 150, y: 20)], style: style)),
        ])
        #expect(AnnotationHitTester.hit(CGPoint(x: 50, y: 50), in: doc, tolerance: 1) == doc.items[0].id)
        #expect(AnnotationHitTester.hit(CGPoint(x: 151, y: 20), in: doc, tolerance: 1) == doc.items[1].id)
        #expect(AnnotationHitTester.hit(CGPoint(x: 100, y: 0), in: doc, tolerance: 1) == nil)
    }

    @Test func emptyFreehandIsNeverHit() {
        let doc = document([.pencil(FreehandShape(points: [], style: style))])
        #expect(AnnotationHitTester.hit(.zero, in: doc, tolerance: 10) == nil)
    }

    @Test func textUsesBoundsWithTolerance() throws {
        let doc = document([.text(TextShape(origin: CGPoint(x: 20, y: 20), string: "Hello", fontSize: 24, color: .defaultRed))])
        let bounds = doc.items[0].bounds
        #expect(AnnotationHitTester.hit(CGPoint(x: bounds.midX, y: bounds.midY), in: doc, tolerance: 0) == doc.items[0].id)
        #expect(AnnotationHitTester.hit(CGPoint(x: bounds.maxX + 3, y: bounds.midY), in: doc, tolerance: 5) == doc.items[0].id)
        #expect(AnnotationHitTester.hit(CGPoint(x: bounds.maxX + 3, y: bounds.midY), in: doc, tolerance: 0) == nil)
    }

    @Test func topmostWins() {
        let doc = document([
            .line(SegmentShape(start: CGPoint(x: 0, y: 50), end: CGPoint(x: 100, y: 50), style: style)),
            .line(SegmentShape(start: CGPoint(x: 50, y: 0), end: CGPoint(x: 50, y: 100), style: style)),
        ])
        #expect(AnnotationHitTester.hit(CGPoint(x: 50, y: 50), in: doc, tolerance: 0) == doc.items[1].id)
        #expect(AnnotationHitTester.hit(CGPoint(x: 10, y: 50), in: doc, tolerance: 0) == doc.items[0].id)
    }

    @Test func negativeToleranceIsTreatedAsZero() {
        let doc = document([.line(SegmentShape(start: CGPoint(x: 0, y: 50), end: CGPoint(x: 100, y: 50), style: style))])
        #expect(AnnotationHitTester.hit(CGPoint(x: 50, y: 51), in: doc, tolerance: -10) == doc.items[0].id)
    }
}
