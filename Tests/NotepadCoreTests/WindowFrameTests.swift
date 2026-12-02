import CoreGraphics
import Testing
@testable import NotepadCore

@Suite struct WindowFrameTests {
    let main = CGRect(x: 0, y: 0, width: 1440, height: 875)
    let right = CGRect(x: 1440, y: 0, width: 1920, height: 1055)

    @Test func keepsAFrameThatFits() {
        let frame = CGRect(x: 100, y: 100, width: 800, height: 600)
        #expect(WindowFrame.fit(frame, in: [main]) == frame)
    }

    @Test func movesAFrameBackOnScreen() {
        let frame = CGRect(x: 1000, y: 500, width: 800, height: 600)
        #expect(WindowFrame.fit(frame, in: [main]) == CGRect(x: 640, y: 275, width: 800, height: 600))
    }

    @Test func shrinksAFrameLargerThanTheScreen() {
        let frame = CGRect(x: -50, y: 0, width: 2000, height: 1000)
        #expect(WindowFrame.fit(frame, in: [main]) == main)
    }

    @Test func staysOnTheScreenItOverlapsMost() {
        let frame = CGRect(x: 1300, y: 100, width: 800, height: 600)
        #expect(WindowFrame.fit(frame, in: [main, right]) == CGRect(x: 1440, y: 100, width: 800, height: 600))
    }

    @Test func usesTheMainScreenWhenTheDisplayIsGone() {
        let frame = CGRect(x: 2000, y: 200, width: 800, height: 600)
        #expect(WindowFrame.fit(frame, in: [main]) == CGRect(x: 640, y: 200, width: 800, height: 600))
    }

    @Test func leavesTheFrameAloneWithoutScreens() {
        let frame = CGRect(x: 5, y: 5, width: 10, height: 10)
        #expect(WindowFrame.fit(frame, in: []) == frame)
    }
}
