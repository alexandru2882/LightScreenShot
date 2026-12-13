import CoreGraphics
import Testing
@testable import Core

@Suite struct WidthTests {
    typealias F = EditorFixture

    @Test func clampedTo3and50() {
        #expect(F.state().lineWidth == 3)
        #expect(F.run(F.state(), .command(.adjustWidth(by: 100))).lineWidth == 50)
        #expect(F.run(F.state(), .command(.adjustWidth(by: -100))).lineWidth == 3)
        #expect(F.run(F.state(), .command(.adjustWidth(by: .infinity))).lineWidth == 3)
    }

    @Test func scrollAndCmdKeysAdjustWidth() {
        let keys = F.run(F.state(), .command(.adjustWidth(by: KeyCommandMap.WIDTH_STEP)), .command(.adjustWidth(by: KeyCommandMap.WIDTH_STEP)))
        #expect(keys.lineWidth == 5)
        let scrolled = F.run(keys, .scroll(deltaY: 7.6, overTextBox: false), .scroll(deltaY: -0.6, overTextBox: false))
        #expect(scrolled.lineWidth == 5)
        #expect(F.run(keys, .scroll(deltaY: 3, overTextBox: false)).lineWidth == 6)
    }

    @Test(arguments: [CGFloat(0.4), -0.4, .nan, .infinity])
    func smallOrInvalidScrollIsIgnored(_ delta: CGFloat) {
        #expect(F.run(F.state(), .scroll(deltaY: delta, overTextBox: false)) == F.state())
    }

    @Test func scrollOverTextBoxWithoutOpenBoxAdjustsWidth() {
        let s = F.run(F.state(tool: .text), .scroll(deltaY: 1, overTextBox: true))
        #expect(s.lineWidth == 4)
        #expect(s.fontSize == 24)
    }

    @Test func widthIsSharedAcrossScreens() throws {
        let s = F.run(F.state(tool: .pencil), .command(.adjustWidth(by: 2)))
        let drawn = F.stroke(s, from: CGPoint(x: 1, y: 1), to: CGPoint(x: 30, y: 30), on: F.otherID)
        guard case .pencil(let shape) = try #require(drawn.document.items.first).kind else {
            Issue.record("expected pencil"); return
        }
        #expect(shape.style.width == 5)
    }
}
