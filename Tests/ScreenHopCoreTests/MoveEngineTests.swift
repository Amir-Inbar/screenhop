import CoreGraphics
import Testing
@testable import ScreenHopCore

@Suite("MoveEngine")
struct MoveEngineTests {
    let clock = FakeClock()
    let displays: FakeDisplays
    let engine: MoveEngine

    init() {
        displays = FakeDisplays([builtin, rightMonitor], clock: clock)
        engine = MoveEngine(displays: displays, clock: clock)
    }

    func window(_ frame: CGRect, fullScreen: Bool = false, windowed: CGRect? = nil) -> FakeWindow {
        FakeWindow(frame: frame, fullScreen: fullScreen, windowedFrame: windowed, clock: clock, displays: displays)
    }

    var fullScreenOnBuiltin: FakeWindow {
        window(builtin.bounds, fullScreen: true, windowed: CGRect(x: 100, y: 100, width: 1200, height: 800))
    }

    // MARK: normal windows

    @Test func movesNormalWindow() throws {
        let w = window(CGRect(x: 100, y: 100, width: 800, height: 600))
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .moved)
        #expect(r.layout == .normal)
        #expect(rightMonitor.visibleFrame.contains(try w.frame()))
        #expect(w.setFullScreenCalls.isEmpty)
        #expect(w.focused)
    }

    @Test func accessibilityErrorOnNormalWindowNeverEntersFullScreen() throws {
        let w = window(CGRect(x: 100, y: 100, width: 800, height: 600))
        w.setFrameError = .accessibility(-25204)
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .failed(.accessibility(-25204), recovery: .notNeeded))
        #expect(w.setFullScreenCalls.isEmpty)
        #expect(try w.isFullScreen() == false)
    }

    @Test func accessibilityErrorOnFullScreenWindowRestoresFullScreen() throws {
        let w = fullScreenOnBuiltin
        w.setFrameError = .accessibility(-25204)
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .failed(.accessibility(-25204), recovery: .restoredFullScreen))
        #expect(try w.isFullScreen())
    }

    @Test func nextWithSingleDisplayIsAlreadyOnTarget() {
        let single = FakeDisplays([builtin], clock: clock)
        let e = MoveEngine(displays: single, clock: clock)
        let w = FakeWindow(frame: CGRect(x: 100, y: 100, width: 800, height: 600), clock: clock, displays: single)
        #expect(e.move(w, to: .next).outcome == .alreadyOnTarget)
        #expect(e.move(w, to: .previous).outcome == .alreadyOnTarget)
    }

    @Test func movesMaximizedWindowAsMaximized() throws {
        let w = window(builtin.visibleFrame)
        let r = engine.move(w, to: .next)
        #expect(r.outcome == .moved)
        #expect(r.layout == .maximized)
        #expect(try w.frame() == rightMonitor.visibleFrame)
    }

    @Test func alreadyOnTargetDoesNothing() {
        let w = fullScreenOnBuiltin
        let r = engine.move(w, to: .number(1))
        #expect(r.outcome == .alreadyOnTarget)
        #expect(w.setFullScreenCalls.isEmpty)
    }

    @Test func missingTargetDisplay() {
        let w = window(CGRect(x: 100, y: 100, width: 800, height: 600))
        #expect(engine.move(w, to: .number(3)).outcome == .failed(.targetDisplayNotFound(.number(3)), recovery: .notNeeded))
    }

    @Test func noDisplays() {
        displays.list = []
        let w = window(CGRect(x: 0, y: 0, width: 10, height: 10))
        #expect(engine.move(w, to: .number(1)).outcome == .failed(.noDisplays, recovery: .notNeeded))
    }

    @Test func normalMoveNotVerified() {
        let w = window(CGRect(x: 100, y: 100, width: 800, height: 600))
        w.rejectMoves = true
        #expect(engine.move(w, to: .number(2)).outcome == .failed(.moveNotVerified, recovery: .notNeeded))
    }

    // MARK: native Full Screen

    @Test func movesFullScreenWindowAndRestoresFullScreen() throws {
        let w = fullScreenOnBuiltin
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .moved)
        #expect(r.layout == .fullScreen)
        #expect(try w.isFullScreen())
        #expect(try w.frame() == rightMonitor.bounds)
        #expect(w.setFullScreenCalls == [false, true])
        #expect(w.focused)
        // Bounded: two 0.7s transitions plus settling, well under the timeouts.
        #expect(clock.now() < 3)
    }

    @Test func fullScreenUnsupportedLeavesWindowAlone() throws {
        let w = fullScreenOnBuiltin
        w.settable = false
        let r = engine.move(w, to: .number(2))
        guard case .failed(.unsupportedWindow, .notNeeded) = r.outcome else { Issue.record("\(r.outcome)"); return }
        #expect(w.setFullScreenCalls.isEmpty)
        #expect(try w.frame() == builtin.bounds)
    }

    @Test func exitTimeoutIsBoundedAndReportsFullScreenStillIntact() throws {
        let w = fullScreenOnBuiltin
        w.ignoreExit = true
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .failed(.fullScreenExitTimedOut, recovery: .restoredFullScreen))
        #expect(clock.now() <= MoveTimeouts().exitFullScreen + 0.2)
        #expect(try w.isFullScreen())
    }

    @Test func failedMoveRestoresFullScreenOnSource() throws {
        let w = fullScreenOnBuiltin
        w.rejectMoves = true
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .failed(.moveNotVerified, recovery: .restoredFullScreen))
        #expect(try w.isFullScreen())
        #expect(try w.frame() == builtin.bounds)
    }

    @Test func enterRetriedOnceThenSucceeds() throws {
        let w = fullScreenOnBuiltin
        w.enterIgnoredCount = 1
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .moved)
        #expect(w.setFullScreenCalls == [false, true, true])
        #expect(try w.frame() == rightMonitor.bounds)
    }

    @Test func enterNeverConfirmedReportsFailure() throws {
        let w = fullScreenOnBuiltin
        w.ignoreEnter = true
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .failed(.fullScreenRestoreTimedOut, recovery: .failed))
        // Window is still on the destination, just windowed: nothing else was touched.
        #expect(rightMonitor.visibleFrame.contains(try w.frame()))
        #expect(clock.now() <= 3 + 2 * 4 + 2)
    }

    @Test func targetDisconnectedMidTransitionRecovers() throws {
        let w = fullScreenOnBuiltin
        displays.disconnect = (uuid: "RIGHT", at: 0.3) // during the exit animation
        let r = engine.move(w, to: .number(2))
        #expect(r.outcome == .failed(.displayDisconnected, recovery: .restoredFullScreen))
        #expect(try w.isFullScreen())
        #expect(try w.frame() == builtin.bounds)
    }

    @Test func windowClosedMidMove() {
        let w = fullScreenOnBuiltin
        w.lostAt = 0.4
        #expect(engine.move(w, to: .number(2)).outcome == .failed(.windowLost, recovery: .failed))
    }

    // MARK: coordination

    @Test func coordinatorRejectsConcurrentRequests() {
        let c = MoveCoordinator()
        var innerRan = false
        var innerResult: Int? = 99
        let outer = c.runExclusive { () -> Int in
            innerResult = c.runExclusive { innerRan = true; return 2 } // press while busy
            return 1
        }
        #expect(outer == 1)
        #expect(innerRan == false)
        #expect(innerResult == nil)
        #expect(c.runExclusive { 3 } == 3) // free again afterwards
    }
}
