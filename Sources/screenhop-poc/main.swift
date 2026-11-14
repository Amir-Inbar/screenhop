// ScreenHop Phase 2 proof of concept.
//
// Usage:
//   screenhop-poc list-displays
//   screenhop-poc check-permission
//   screenhop-poc inspect [--delay SECONDS]
//   screenhop-poc move --to <N|next|prev> [--delay SECONDS]
//
// The delay (default 3s) lets you click the target window after starting the
// command from a terminal. Only the focused window of the frontmost app is
// ever touched. Accessibility permission is granted to the app that RUNS this
// tool (Terminal, iTerm, IDE), not to the tool itself.

import Foundation
import ScreenHopCore
import ScreenHopMac

func usage() -> Never {
    print("""
    usage:
      screenhop-poc list-displays
      screenhop-poc check-permission
      screenhop-poc inspect [--delay SECONDS]
      screenhop-poc move --to <N|next|prev> [--delay SECONDS]
    """)
    exit(2)
}

func option(_ name: String, in args: [String]) -> String? {
    guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
    return args[i + 1]
}

func requirePermission() {
    guard AccessibilityPermission.isTrusted(prompt: true) else {
        print("""
        Accessibility permission is required.
        macOS should have opened a prompt. Enable the app running this command
        (e.g. Terminal) in System Settings > Privacy & Security > Accessibility,
        then run the command again.
        """)
        exit(3)
    }
}

func countdown(_ args: [String]) {
    let delay = Double(option("--delay", in: args) ?? "3") ?? 3
    guard delay > 0 else { return }
    print("Focus the target window now… (\(delay)s)")
    Thread.sleep(forTimeInterval: delay)
}

let args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else { usage() }
let provider = SystemDisplays()

switch command {
case "list-displays":
    let numbered = DisplayResolver.assign(provider.currentDisplays())
    if numbered.isEmpty { print("No displays found."); exit(1) }
    for nd in numbered {
        let d = nd.display
        print("Display \(nd.number): \(d.name)\(d.isBuiltin ? " (built-in)" : " (external)")")
        print("  uuid:      \(d.uuid)")
        print("  pixels:    \(d.pixelWidth)x\(d.pixelHeight)")
        print("  bounds:    \(d.bounds)")
        print("  visible:   \(d.visibleFrame)")
    }

case "check-permission":
    print(AccessibilityPermission.isTrusted(prompt: true) ? "Accessibility: granted" : "Accessibility: NOT granted")

case "inspect":
    requirePermission()
    countdown(args)
    do {
        let w = try FocusedWindow.current()
        let numbered = DisplayResolver.assign(provider.currentDisplays())
        let frame = try w.frame()
        let fs = try w.isFullScreen()
        let nd = Geometry.display(for: frame, in: numbered)
        let layout = fs ? WindowLayout.fullScreen
            : nd.map { Geometry.classify(frame, visible: $0.display.visibleFrame) } ?? .normal
        print("app:         \(w.appName) (pid \(w.pid))")
        print("frame:       \(frame)")
        print("display:     \(nd.map { "Display \($0.number) – \($0.display.name)" } ?? "none")")
        print("layout:      \(layout.rawValue)")
        print("full screen: \(fs) (toggle supported: \(w.canToggleFullScreen()))")
    } catch {
        print("error: \(error)")
        exit(1)
    }

case "move":
    guard let raw = option("--to", in: args) else { usage() }
    let target: MoveTarget
    switch raw {
    case "next": target = .next
    case "prev", "previous": target = .previous
    default:
        guard let n = Int(raw), n >= 1 else { usage() }
        target = .number(n)
    }
    requirePermission()
    countdown(args)
    do {
        let window = try FocusedWindow.current()
        let engine = MoveEngine(displays: provider)
        let start = Date()
        guard let report = MoveCoordinator().runExclusive({ engine.move(window, to: target) }) else {
            print("busy"); exit(1)
        }
        report.log.forEach { print($0) }
        print(String(format: "result: %@ (%.2fs)", String(describing: report.outcome), Date().timeIntervalSince(start)))
        if case .failed = report.outcome { exit(1) }
    } catch {
        print("error: \(error)")
        exit(1)
    }

default:
    usage()
}
