import AppKit
import ScreenHopCore
import SwiftUI

/// Development-only: renders each settings page to PNG for design review
/// without Screen Recording permission. Only active in a dev bundle, and only
/// writes inside the workspace after PathGuard validation.
@MainActor
enum DevSnapshots {
    static func runIfRequested(model: AppModel) -> Bool {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render-icon"), i + 1 < args.count {
            if let dir = validatedDirectory(args[i + 1]) { renderIcon(into: dir) }
            return true
        }
        guard let i = args.firstIndex(of: "--render-snapshots"), i + 1 < args.count else { return false }
        guard let dir = validatedDirectory(args[i + 1]) else { return true }
        let appearances: [(String, NSAppearance.Name)] = [("light", .aqua), ("dark", .darkAqua)]
        for (suffix, name) in appearances {
            for page in SettingsPage.allCases {
                model.page = page
                // Render as the key window so controls use the accent color.
                let view = SettingsView().environmentObject(model).environment(\.controlActiveState, .key)
                let hosting = NSHostingView(rootView: view)
                hosting.appearance = NSAppearance(named: name)
                let size = NSSize(width: 860, height: 600)
                let window = SnapshotWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                                            backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: name)
                window.contentView = hosting
                hosting.frame = NSRect(origin: .zero, size: size)
                hosting.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.3))
                guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { continue }
                hosting.cacheDisplay(in: hosting.bounds, to: rep)
                let url = URL(fileURLWithPath: dir).appendingPathComponent("\(page.rawValue)-\(suffix).png")
                try? rep.representation(using: .png, properties: [:])?.write(to: url, options: .atomic)
            }
        }
        model.page = .displays
        return true
    }

    /// PathGuard-validated directory inside the workspace (dev bundle only).
    private static func validatedDirectory(_ path: String) -> String? {
        let info = Bundle.main.infoDictionary ?? [:]
        guard let root = info["ScreenHopDevWorkspaceRoot"] as? String,
              let pathGuard = try? PathGuard(workspaceRoot: root, home: NSHomeDirectory()),
              case .success(let dir) = pathGuard.validateDestination(path) else {
            FileHandle.standardError.write(Data("render directory rejected\n".utf8))
            return nil
        }
        do {
            try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        } catch {
            FileHandle.standardError.write(Data("cannot create render directory\n".utf8))
            return nil
        }
        return dir
    }

    /// Writes AppIcon.iconset (for iconutil) and a 1024 px PNG, at exact pixel
    /// sizes. The artwork follows the macOS icon grid (about 80% of the canvas).

    private static func renderIcon(into dir: String) {
        let iconset = URL(fileURLWithPath: dir).appendingPathComponent("AppIcon.iconset")
        try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
        func write(_ pixels: Int, to url: URL) {
            let size = CGFloat(pixels)
            let artwork = ZStack { AppIconView(size: size * 0.805) }.frame(width: size, height: size)
            let renderer = ImageRenderer(content: artwork)
            renderer.scale = 1
            guard let cg = renderer.cgImage else { return }
            let rep = NSBitmapImageRep(cgImage: cg)
            try? rep.representation(using: .png, properties: [:])?.write(to: url, options: .atomic)
        }
        for base in [16, 32, 128, 256, 512] {
            write(base, to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
            write(base * 2, to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
        }
        write(1024, to: URL(fileURLWithPath: dir).appendingPathComponent("app-icon-1024.png"))
    }
}

/// Reports itself as key and main so AppKit controls (switches, selection)
/// render in their active colors, as in the real, focused settings window.
private final class SnapshotWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    override var canBecomeKey: Bool { true }
}
