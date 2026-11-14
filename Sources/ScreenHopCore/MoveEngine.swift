import CoreGraphics
import Foundation

/// Errors a window adapter may throw.
public enum WindowError: Error, Equatable, Sendable {
    /// The window closed or became invalid.
    case windowLost
    /// An Accessibility call failed with this AXError code.
    case accessibility(Int32)
}

/// Abstraction over one application window (implemented with AX in
/// ScreenHopMac, and with fakes in tests).
public protocol WindowHandle: AnyObject {
    var appName: String { get }
    func isFullScreen() throws -> Bool
    /// Whether the app lets us toggle native Full Screen via Accessibility.
    func canToggleFullScreen() -> Bool
    func setFullScreen(_ value: Bool) throws
    func frame() throws -> CGRect
    func setFrame(_ frame: CGRect) throws
    /// Raise the window and activate its app (best effort).
    func focus()
}

/// Time source; injectable so tests run instantly and deterministically.
public protocol Clock: AnyObject {
    /// Monotonic seconds.
    func now() -> TimeInterval
    func sleep(_ seconds: TimeInterval)
}

public final class SystemClock: Clock {
    public init() {}
    public func now() -> TimeInterval { ProcessInfo.processInfo.systemUptime }
    public func sleep(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }
}

public struct MoveTimeouts: Sendable {
    public var exitFullScreen: TimeInterval = 3.0
    public var enterFullScreen: TimeInterval = 4.0
    public var moveSettle: TimeInterval = 1.5
    /// A window frame must stay unchanged this long to count as "settled".
    public var stableFor: TimeInterval = 0.15
    public var poll: TimeInterval = 0.05
    public init() {}
}

public enum MoveFailure: Error, Equatable, Sendable {
    case noDisplays
    case windowOffscreen
    case targetDisplayNotFound(MoveTarget)
    case unsupportedWindow(String)
    case fullScreenExitTimedOut
    case moveNotVerified
    case fullScreenRestoreTimedOut
    case displayDisconnected
    case windowLost
    case accessibility(Int32)
    case busy
}

public enum Recovery: Equatable, Sendable {
    case notNeeded
    /// Full Screen was re-entered on the display the window ended up on.
    case restoredFullScreen
    case failed
}

public enum MoveOutcome: Equatable, Sendable {
    case moved
    case alreadyOnTarget
    case failed(MoveFailure, recovery: Recovery)
}

public struct MoveReport: Equatable, Sendable {
    public var outcome: MoveOutcome
    public var layout: WindowLayout?
    public var sourceNumber: Int?
    public var targetNumber: Int?
    public var log: [String]
}

/// Moves one window to another display, preserving native Full Screen.
///
/// Full Screen sequence (all waits are state-polled with bounded timeouts):
///   exit Full Screen -> wait until not full screen AND frame settled ->
///   check target still connected -> set frame on target -> verify ->
///   enter Full Screen -> wait until full screen AND on target -> focus.
/// Only the given window is touched.
public final class MoveEngine {
    let displays: DisplayProvider
    let clock: Clock
    let timeouts: MoveTimeouts
    let savedAssignments: () -> [String: Int]

    public init(displays: DisplayProvider, clock: Clock = SystemClock(), timeouts: MoveTimeouts = MoveTimeouts(),
                savedAssignments: @escaping () -> [String: Int] = { [:] }) {
        self.displays = displays
        self.clock = clock
        self.timeouts = timeouts
        self.savedAssignments = savedAssignments
    }

    public func move(_ window: WindowHandle, to target: MoveTarget) -> MoveReport {
        var report = MoveReport(outcome: .moved, layout: nil, sourceNumber: nil, targetNumber: nil, log: [])
        func log(_ s: String) { report.log.append(String(format: "[%.2fs] ", clock.now()) + s) }
        func fail(_ f: MoveFailure, _ r: Recovery = .notNeeded) -> MoveReport {
            log("FAILED: \(f) (recovery: \(r))")
            report.outcome = .failed(f, recovery: r)
            return report
        }

        // Recovery re-enters Full Screen, so it only applies to windows that
        // started in Full Screen; a normal window must never be put into it.
        var startedFullScreen = false

        do {
            let numbered = DisplayResolver.assign(displays.currentDisplays(), saved: savedAssignments())
            guard !numbered.isEmpty else { return fail(.noDisplays) }
            let startFrame = try window.frame()
            guard let source = Geometry.display(for: startFrame, in: numbered) else { return fail(.windowOffscreen) }
            report.sourceNumber = source.number
            guard let dest = target.resolve(in: numbered, currentUUID: source.display.uuid) else {
                return fail(.targetDisplayNotFound(target))
            }
            report.targetNumber = dest.number
            log("\(window.appName): Display \(source.number) -> Display \(dest.number) (\(dest.display.name))")

            let fullScreen = try window.isFullScreen()
            startedFullScreen = fullScreen
            let layout = fullScreen ? WindowLayout.fullScreen : Geometry.classify(startFrame, visible: source.display.visibleFrame)
            report.layout = layout
            log("layout: \(layout.rawValue), frame: \(startFrame)")

            if dest.display.uuid == source.display.uuid {
                log("already on target display; nothing to do")
                report.outcome = .alreadyOnTarget
                return report
            }

            if !fullScreen {
                let newFrame = Geometry.map(startFrame, layout: layout,
                                            from: source.display.visibleFrame, to: dest.display.visibleFrame)
                guard try place(window, at: newFrame, on: dest, log: log) else { return fail(.moveNotVerified) }
                window.focus()
                log("done")
                return report
            }

            // --- Native Full Screen path ---
            guard window.canToggleFullScreen() else {
                return fail(.unsupportedWindow("app does not allow toggling Full Screen via Accessibility"))
            }

            log("exiting Full Screen")
            try window.setFullScreen(false)
            let exited = try waitSettled(window, timeout: timeouts.exitFullScreen) { !(try window.isFullScreen()) }
            guard exited else { return fail(.fullScreenExitTimedOut, recover(window, log: log)) }
            log("exited Full Screen")

            guard isConnected(dest.display) else { return fail(.displayDisconnected, recover(window, log: log)) }

            let windowed = try window.frame()
            let windowedSource = Geometry.display(for: windowed, in: numbered)?.display ?? source.display
            let newFrame = Geometry.map(windowed, layout: .normal,
                                        from: windowedSource.visibleFrame, to: dest.display.visibleFrame)
            guard try place(window, at: newFrame, on: dest, log: log) else {
                return fail(.moveNotVerified, recover(window, log: log))
            }
            guard isConnected(dest.display) else { return fail(.displayDisconnected, recover(window, log: log)) }

            log("entering Full Screen on Display \(dest.number)")
            if try !enterFullScreen(window, on: dest) {
                log("Full Screen not confirmed; retrying once")
                if try !enterFullScreen(window, on: dest) { return fail(.fullScreenRestoreTimedOut, .failed) }
            }
            window.focus()
            log("done")
            return report
        } catch WindowError.windowLost {
            return fail(.windowLost, .failed)
        } catch WindowError.accessibility(let code) {
            guard startedFullScreen else { return fail(.accessibility(code)) }
            return fail(.accessibility(code), recover(window, log: { report.log.append($0) }))
        } catch {
            return fail(.accessibility(-1), .failed)
        }
    }

    // MARK: - Steps

    private func place(_ window: WindowHandle, at frame: CGRect, on dest: NumberedDisplay,
                       log: (String) -> Void) throws -> Bool {
        log("setting frame \(frame)")
        try window.setFrame(frame)
        let ok = try waitSettled(window, timeout: timeouts.moveSettle) { try self.isOn(window, dest) }
        log(ok ? "verified on Display \(dest.number)" : "window did not land on Display \(dest.number)")
        return ok
    }

    private func enterFullScreen(_ window: WindowHandle, on dest: NumberedDisplay) throws -> Bool {
        try window.setFullScreen(true)
        return try waitSettled(window, timeout: timeouts.enterFullScreen) {
            try window.isFullScreen() && self.isOn(window, dest)
        }
    }

    /// Best-effort: put the window back into Full Screen wherever it is.
    private func recover(_ window: WindowHandle, log: (String) -> Void) -> Recovery {
        log("recovery: re-entering Full Screen in place")
        do {
            if try window.isFullScreen() { return .restoredFullScreen }
            try window.setFullScreen(true)
            let ok = try waitSettled(window, timeout: timeouts.enterFullScreen) { try window.isFullScreen() }
            return ok ? .restoredFullScreen : .failed
        } catch {
            return .failed
        }
    }

    private func isOn(_ window: WindowHandle, _ dest: NumberedDisplay) throws -> Bool {
        let f = try window.frame()
        let current = Geometry.display(for: f, in: [dest] + otherDisplays(excluding: dest))
        return current?.display.uuid == dest.display.uuid
    }

    private func otherDisplays(excluding dest: NumberedDisplay) -> [NumberedDisplay] {
        displays.currentDisplays()
            .filter { $0.uuid != dest.display.uuid }
            .map { NumberedDisplay(number: 0, display: $0) }
    }

    private func isConnected(_ display: Display) -> Bool {
        displays.currentDisplays().contains { $0.uuid == display.uuid }
    }

    /// Polls until `condition` holds AND the window frame has been unchanged
    /// for `stableFor` seconds, or until `timeout` elapses.
    private func waitSettled(_ window: WindowHandle, timeout: TimeInterval,
                             _ condition: () throws -> Bool) throws -> Bool {
        let deadline = clock.now() + timeout
        var lastFrame: CGRect?
        var stableSince = clock.now()
        while true {
            let f = try window.frame()
            if f != lastFrame { lastFrame = f; stableSince = clock.now() }
            if try condition(), clock.now() - stableSince >= timeouts.stableFor { return true }
            if clock.now() >= deadline { return false }
            clock.sleep(timeouts.poll)
        }
    }
}

/// Serializes move requests: a new request is rejected while one is running
/// (protects against rapid repeated shortcut presses).
public final class MoveCoordinator: @unchecked Sendable {
    private let lock = NSLock()
    private var running = false
    public init() {}

    /// Runs `body` if no move is in progress; otherwise returns nil.
    public func runExclusive<T>(_ body: () -> T) -> T? {
        lock.lock()
        if running { lock.unlock(); return nil }
        running = true
        lock.unlock()
        defer { lock.lock(); running = false; lock.unlock() }
        return body()
    }
}
