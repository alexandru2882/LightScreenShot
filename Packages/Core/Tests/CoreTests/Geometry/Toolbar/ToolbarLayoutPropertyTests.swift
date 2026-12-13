import CoreGraphics
import Testing
@testable import Core

/// Deterministic SplitMix64 generator so the property test is reproducible.
private struct SplitMix64 {
    private(set) var state: UInt64

    init(seed: UInt64) { state = seed }

    /// Returns the next value and the advanced generator (no in-place mutation of callers' copies).
    func next() -> (value: UInt64, generator: SplitMix64) {
        let advanced = state &+ 0x9E37_79B9_7F4A_7C15
        var z = advanced
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return (z ^ (z >> 31), SplitMix64(seed: advanced))
    }

    /// Integer in `range`, as a CGFloat, plus the advanced generator.
    func integer(in range: ClosedRange<Int>) -> (value: CGFloat, generator: SplitMix64) {
        let (raw, generator) = next()
        let span = UInt64(range.upperBound - range.lowerBound + 1)
        return (CGFloat(range.lowerBound + Int(raw % span)), generator)
    }
}

/// Random selection fully inside `bounds`, integral, at least 1×1 pt.
private func randomSelection(in bounds: CGRect, using gen: SplitMix64) -> (CGRect, SplitMix64) {
    let (x, g1) = gen.integer(in: Int(bounds.minX)...Int(bounds.maxX) - 1)
    let (y, g2) = g1.integer(in: Int(bounds.minY)...Int(bounds.maxY) - 1)
    let (w, g3) = g2.integer(in: 1...Int(bounds.maxX - x))
    let (h, g4) = g3.integer(in: 1...Int(bounds.maxY - y))
    return (CGRect(x: x, y: y, width: w, height: h), g4)
}

extension ToolbarLayoutTests {
    private static let propertySeed: UInt64 = 0x5EED_1234
    private static let iterationsPerCase = 4000
    private static let propertyBounds: [CGRect] = [
        CGRect(x: 0, y: 0, width: 1440, height: 900),
        CGRect(x: 0, y: 0, width: 1080, height: 1920),
        CGRect(x: -1920, y: 0, width: 1920, height: 1080),
        CGRect(x: -1080, y: -500, width: 1080, height: 1920),
        CGRect(x: 1440, y: -300, width: 1080, height: 1920),
    ]
    private static let propertyActionSizes = [CGSize(width: 120, height: 29), CGSize(width: 150, height: 29)]
    private static let propertyToolsSizes = [CGSize(width: 29, height: 225), CGSize(width: 29, height: 275)]

    /// Hand-picked selections at every edge and corner of `bounds`.
    private static func edgeSelections(in bounds: CGRect) -> [CGRect] {
        let sizes = [CGSize(width: 1, height: 1), CGSize(width: 50, height: 50), CGSize(width: 400, height: 300)]
        let fractions: [CGFloat] = [0, 0.5, 1]
        let anchored = sizes.flatMap { size in
            fractions.flatMap { fx in
                fractions.map { fy in
                    CGRect(
                        x: bounds.minX + fx * (bounds.width - size.width),
                        y: bounds.minY + fy * (bounds.height - size.height),
                        width: size.width, height: size.height)
                }
            }
        }
        let strips = [
            bounds,
            CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: 40),
            CGRect(x: bounds.minX, y: bounds.maxY - 40, width: bounds.width, height: 40),
            CGRect(x: bounds.minX, y: bounds.minY, width: 40, height: bounds.height),
            CGRect(x: bounds.maxX - 40, y: bounds.minY, width: 40, height: bounds.height),
        ]
        return anchored + strips
    }

    private static func selections(in bounds: CGRect, seed: UInt64) -> [CGRect] {
        let random = (0..<iterationsPerCase).reduce(into: (gen: SplitMix64(seed: seed), rects: [CGRect]())) { acc, _ in
            let (rect, next) = randomSelection(in: bounds, using: acc.gen)
            acc = (next, acc.rects + [rect])
        }
        return edgeSelections(in: bounds) + random.rects
    }

    private static func fits(_ tools: CGRect, bounds: CGRect, action: CGRect) -> Bool {
        bounds.contains(tools) && !tools.intersects(action)
    }

    /// What the plan guarantees for one layout (plan §4.6):
    /// - the action bar is always fully on screen (candidates are checked, the forced position fits
    ///   any screen at least 40 + width by height);
    /// - whenever some tools candidate 0–5 fits for the chosen action bar, the tools bar fits too
    ///   (on screen, not intersecting);
    /// - otherwise the tools bar is candidate 5 (the documented fallback), which may intersect the
    ///   action bar or leave the screen (see openQuestions in the task report).
    private static func checkGuarantees(sel: CGRect, bounds: CGRect, actionSize: CGSize, toolsSize: CGSize) {
        let frames = ToolbarLayout.layout(selection: sel, bounds: bounds, actionSize: actionSize, toolsSize: toolsSize)
        #expect(bounds.contains(frames.action), "action off screen: \(sel) in \(bounds)")
        let candidates = (0...ToolbarLayout.lastCandidate).map {
            ToolbarLayout.toolsCandidate($0, selection: sel, size: toolsSize, bounds: bounds, action: frames.action)
        }
        if candidates.contains(where: { fits($0, bounds: bounds, action: frames.action) }) {
            #expect(fits(frames.tools, bounds: bounds, action: frames.action), "tools misplaced: \(sel) in \(bounds)")
        } else {
            #expect(frames.tools == candidates[ToolbarLayout.lastCandidate], "fallback is not candidate 5: \(sel)")
            #expect(frames.tools.maxY <= bounds.maxY)
        }
    }

    @Test func barsNeverIntersectOrLeaveScreen() {
        for (index, bounds) in Self.propertyBounds.enumerated() {
            let sels = Self.selections(in: bounds, seed: Self.propertySeed &+ UInt64(index))
            for actionSize in Self.propertyActionSizes {
                for toolsSize in Self.propertyToolsSizes {
                    sels.forEach {
                        Self.checkGuarantees(sel: $0, bounds: bounds, actionSize: actionSize, toolsSize: toolsSize)
                    }
                }
            }
        }
    }

    @Test func splitMixIsDeterministic() {
        let first = SplitMix64(seed: 42).next()
        let again = SplitMix64(seed: 42).next()
        #expect(first.value == again.value)
        #expect(first.generator.next().value != first.value)
    }
}
