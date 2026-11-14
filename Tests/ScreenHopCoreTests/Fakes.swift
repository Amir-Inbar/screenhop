import CoreGraphics
import Foundation
@testable import ScreenHopCore

// Deterministic fakes. No real windows, displays, or sleeps are involved.

final class FakeClock: Clock {
    var t: TimeInterval = 0
    func now() -> TimeInterval { t }
    func sleep(_ seconds: TimeInterval) { t += seconds }
}

let builtin = Display(displayID: 1, uuid: "BUILTIN", name: "Built-in", bounds: CGRect(x: 0, y: 0, width: 1728, height: 1117),
                      visibleFrame: CGRect(x: 0, y: 33, width: 1728, height: 1020), isBuiltin: true)
let rightMonitor = Display(displayID: 2, uuid: "RIGHT", name: "Right", bounds: CGRect(x: 1728, y: -200, width: 2560, height: 1440),
                           visibleFrame: CGRect(x: 1728, y: -175, width: 2560, height: 1415), isBuiltin: false)
let leftMonitor = Display(displayID: 3, uuid: "LEFT", name: "Left", bounds: CGRect(x: -1920, y: 0, width: 1920, height: 1080),
                          isBuiltin: false)

final class FakeDisplays: DisplayProvider {
    var list: [Display]
    let clock: FakeClock
    /// Simulate a display disappearing at a given time.
    var disconnect: (uuid: String, at: TimeInterval)?
    init(_ list: [Display], clock: FakeClock) { self.list = list; self.clock = clock }
    func currentDisplays() -> [Display] {
        guard let d = disconnect, clock.now() >= d.at else { return list }
        return list.filter { $0.uuid != d.uuid }
    }
}

/// Models a window whose Full Screen transitions take `transition` seconds,
/// like the real macOS animation.
final class FakeWindow: WindowHandle {
    let appName = "FakeApp"
    let clock: FakeClock
    let displays: FakeDisplays
    var fullScreen: Bool
    var current: CGRect
    var windowedFrame: CGRect
    var transition: TimeInterval = 0.7
    var settable = true
    var ignoreExit = false
    var ignoreEnter = false
    var enterIgnoredCount = 0
    var rejectMoves = false
    var setFrameError: WindowError?
    var lostAt: TimeInterval?
    var focused = false
    var setFullScreenCalls: [Bool] = []
    private var pending: (at: TimeInterval, apply: () -> Void)?

    init(frame: CGRect, fullScreen: Bool = false, windowedFrame: CGRect? = nil, clock: FakeClock, displays: FakeDisplays) {
        self.clock = clock
        self.displays = displays
        self.fullScreen = fullScreen
        self.current = frame
        self.windowedFrame = windowedFrame ?? frame
    }

    private func settle() throws {
        if let lostAt, clock.now() >= lostAt { throw WindowError.windowLost }
        if let p = pending, clock.now() >= p.at { pending = nil; p.apply() }
    }

    func isFullScreen() throws -> Bool { try settle(); return fullScreen }
    func canToggleFullScreen() -> Bool { settable }
    func frame() throws -> CGRect { try settle(); return current }
    func focus() { focused = true }

    func setFullScreen(_ value: Bool) throws {
        try settle()
        setFullScreenCalls.append(value)
        if value == fullScreen || pending != nil { return }
        if !value && ignoreExit { return }
        if value && (ignoreEnter || enterIgnoredCount > 0) { enterIgnoredCount = max(0, enterIgnoredCount - 1); return }
        pending = (clock.now() + transition, { [self] in
            if value {
                windowedFrame = current
                let all = DisplayResolver.assign(displays.currentDisplays())
                let d = Geometry.display(for: current, in: all)?.display ?? builtin
                current = d.bounds
            } else {
                current = windowedFrame
            }
            fullScreen = value
        })
    }

    func setFrame(_ frame: CGRect) throws {
        try settle()
        if let setFrameError { throw setFrameError }
        if rejectMoves || fullScreen { return }
        current = frame
    }
}
