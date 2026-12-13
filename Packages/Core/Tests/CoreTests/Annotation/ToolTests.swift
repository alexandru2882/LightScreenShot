import CoreGraphics
import Foundation
import Testing
@testable import Core

@Suite struct PencilTests {
    @Test func pathRecordsPointsAndWidth() throws {
        let points = [CGPoint(x: 10, y: 10), CGPoint(x: 50, y: 80), CGPoint(x: 90, y: 20)]
        let style = AnnotationFixtures.style(width: 7)
        let draft = try #require(
            Annotation.draft(tool: .pencil, points: points, style: style, fontSize: 24, displayID: 3)
        )
        guard case .pencil(let shape) = draft.kind else {
            Issue.record("expected pencil, got \(draft.kind)")
            return
        }
        #expect(shape.points == points)
        #expect(shape.style.width == 7)
        #expect(shape.style.color == style.color)
        #expect(draft.displayID == 3)
        #expect(shape.path.boundingBoxOfPath == CGRect(x: 10, y: 10, width: 80, height: 70))
    }

    @Test func pencilBoundsIncludeHalfStrokeWidth() {
        let shape = FreehandShape(points: [CGPoint(x: 10, y: 10), CGPoint(x: 30, y: 20)], style: AnnotationFixtures.style(width: 4))
        #expect(AnnotationFixtures.make(.pencil(shape)).bounds == CGRect(x: 8, y: 8, width: 24, height: 14))
    }
}

@Suite struct LineTests {
    @Test func endDotsRadius045w() throws {
        let shape = SegmentShape(start: CGPoint(x: 40, y: 100), end: CGPoint(x: 160, y: 100), style: AnnotationFixtures.style(width: 10))
        #expect(abs(shape.endDotRadius - 4.5) < 1e-12)
        let bitmap = try #require(AnnotationTestBitmap.render([AnnotationFixtures.make(.line(shape))]))
        // Butt caps stop at the end points; only the dots reach 3 pt past them.
        #expect(bitmap.pixel(x: 37, y: 100).maxChannelDifference(to: .white) > 100)
        #expect(bitmap.pixel(x: 162, y: 100).maxChannelDifference(to: .white) > 100)
        #expect(bitmap.pixel(x: 34, y: 100) == .white)
        #expect(bitmap.pixel(x: 166, y: 100) == .white)
    }
}

@Suite struct ShapeTests {
    @Test func normalizedRectFromAnyDragDirection() {
        let expected = CGRect(x: 10, y: 20, width: 30, height: 40)
        let corners = [
            (CGPoint(x: 10, y: 20), CGPoint(x: 40, y: 60)),
            (CGPoint(x: 40, y: 60), CGPoint(x: 10, y: 20)),
            (CGPoint(x: 40, y: 20), CGPoint(x: 10, y: 60)),
            (CGPoint(x: 10, y: 60), CGPoint(x: 40, y: 20)),
        ]
        for (from, to) in corners {
            #expect(BoxShape(from: from, to: to, style: AnnotationFixtures.style()).rect == expected)
            let draft = Annotation.draft(tool: .rectangle, points: [from, CGPoint(x: 99, y: 99), to], style: AnnotationFixtures.style(), fontSize: 24, displayID: 1)
            #expect(draft?.kind == .rectangle(BoxShape(rect: expected, style: AnnotationFixtures.style())))
        }
        let negative = BoxShape(rect: CGRect(x: 40, y: 60, width: -30, height: -40), style: AnnotationFixtures.style())
        #expect(negative.rect == expected)
    }

    @Test func ellipseDraftUsesNormalizedRect() {
        let draft = Annotation.draft(tool: .ellipse, points: [CGPoint(x: 50, y: 50), CGPoint(x: 0, y: 10)], style: AnnotationFixtures.style(), fontSize: 24, displayID: 1)
        #expect(draft?.kind == .ellipse(BoxShape(rect: CGRect(x: 0, y: 10, width: 50, height: 40), style: AnnotationFixtures.style())))
    }
}

@Suite struct MarkerTests {
    private let crossing = [
        CGPoint(x: 20, y: 20), CGPoint(x: 180, y: 180), CGPoint(x: 180, y: 20), CGPoint(x: 20, y: 180),
    ]

    @Test func usesColorAtAlpha03() throws {
        let style = AnnotationFixtures.style(width: 20, color: RGBAColor(red: 0, green: 0, blue: 1, alpha: 1))
        let draft = try #require(Annotation.draft(tool: .marker, points: crossing, style: style, fontSize: 24, displayID: 1))
        guard case .marker(let shape) = draft.kind else {
            Issue.record("expected marker, got \(draft.kind)")
            return
        }
        #expect(shape.style.color == RGBAColor(red: 0, green: 0, blue: 1, alpha: CoreConstants.MARKER_ALPHA))
        #expect(shape.style.width == 20)
        // Blue at 30 % over white: R,G ≈ 255·0.7 ≈ 178, B = 255.
        let bitmap = try #require(AnnotationTestBitmap.render([draft]))
        let pixel = bitmap.pixel(x: 60, y: 60)
        #expect(abs(Int(pixel.red) - 178) <= 2)
        #expect(pixel.blue == 255)
    }

    @Test func overlapsDoNotDarken() throws {
        let style = AnnotationFixtures.style(width: 20)
        let draft = try #require(Annotation.draft(tool: .marker, points: crossing, style: style, fontSize: 24, displayID: 1))
        let bitmap = try #require(AnnotationTestBitmap.render([draft]))
        let single = bitmap.pixel(x: 60, y: 60)
        let overlap = bitmap.pixel(x: 100, y: 100)
        #expect(single != .white)
        #expect(overlap.maxChannelDifference(to: single) <= 1)
    }
}
