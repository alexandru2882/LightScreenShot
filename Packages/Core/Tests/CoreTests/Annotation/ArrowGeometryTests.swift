import CoreGraphics
import Foundation
import Testing
@testable import Core

@Suite struct ArrowGeometryTests {
    private let tolerance: CGFloat = 1e-9

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(b.x - a.x, b.y - a.y)
    }

    @Test func headLength4wPlus15() {
        #expect(ArrowGeometry.headLength(width: 3) == 27)
        #expect(ArrowGeometry.headLength(width: 10) == 55)
        let geometry = ArrowGeometry(tail: .zero, tip: CGPoint(x: 100, y: 0), width: 3)
        #expect(geometry.head.count == 3)
        #expect(geometry.head[0] == CGPoint(x: 100, y: 0))
        #expect(abs(distance(geometry.head[0], geometry.head[1]) - 27) < tolerance)
        #expect(abs(distance(geometry.head[0], geometry.head[2]) - 27) < tolerance)
    }

    @Test func wingsAtPiOver16() {
        let tip = CGPoint(x: 50, y: 50)
        let tail = CGPoint(x: 150, y: 150)
        let geometry = ArrowGeometry(tail: tail, tip: tip, width: 5)
        let theta = atan2(tail.y - tip.y, tail.x - tip.x)  // tip → tail
        let wingAngles = geometry.head.dropFirst().map { atan2($0.y - tip.y, $0.x - tip.x) - theta }
        let sorted = wingAngles.sorted()
        #expect(abs(sorted[0] + .pi / 16) < tolerance)
        #expect(abs(sorted[1] - .pi / 16) < tolerance)
        #expect(ArrowGeometry.wingAngle == .pi / 16)
    }

    @Test func shaftOnlyWhenLongerThanHead() throws {
        let width: CGFloat = 3  // L = 27, shaft inset = 24
        let short = ArrowGeometry(tail: CGPoint(x: 27, y: 0), tip: .zero, width: width)
        #expect(short.shaft == nil)  // length² == L², not strictly greater
        let long = ArrowGeometry(tail: CGPoint(x: 100, y: 0), tip: .zero, width: width)
        let shaft = try #require(long.shaft)
        #expect(shaft.start == CGPoint(x: 100, y: 0))
        #expect(abs(shaft.end.x - 24) < tolerance)
        #expect(abs(shaft.end.y) < tolerance)
        #expect(ArrowGeometry.shaftInset(width: width) == 24)
    }

    @Test func degenerateArrowHasHeadButNoShaft() {
        let geometry = ArrowGeometry(tail: CGPoint(x: 5, y: 5), tip: CGPoint(x: 5, y: 5), width: 3)
        #expect(geometry.shaft == nil)
        #expect(geometry.head.count == 3)
        #expect(geometry == ArrowGeometry(tail: CGPoint(x: 5, y: 5), tip: CGPoint(x: 5, y: 5), width: 3))
    }

    @Test func segmentShapeArrowGeometryUsesStartAsTailAndEndAsTip() {
        let shape = SegmentShape(start: .zero, end: CGPoint(x: 100, y: 0), style: AnnotationFixtures.style(width: 3))
        #expect(shape.arrowGeometry == ArrowGeometry(tail: .zero, tip: CGPoint(x: 100, y: 0), width: 3))
    }
}
