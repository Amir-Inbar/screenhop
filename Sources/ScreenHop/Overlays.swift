import AppKit
import ScreenHopCore
import ScreenHopMac
import SwiftUI

/// A borderless, click-through panel that never takes focus and also appears
/// over Full Screen apps.
final class OverlayPanel: NSPanel {
    private var generation: UInt = 0

    init(size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func present(_ view: some View, on screen: NSScreen?, verticalFraction: CGFloat, duration: TimeInterval) {
        contentView = NSHostingView(rootView: view)
        let s = screen ?? NSScreen.main ?? NSScreen.screens.first
        if let f = s?.frame {
            setFrameOrigin(NSPoint(x: f.midX - frame.width / 2, y: f.minY + f.height * verticalFraction - frame.height / 2))
        }
        alphaValue = 0
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.15; animator().alphaValue = 1 }
        // A newer message replaces this one; only the latest schedules the fade.
        generation &+= 1
        let current = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            guard let self, self.generation == current else { return }
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.35; self.animator().alphaValue = 0 },
                                                 completionHandler: { [weak self] in
                                                     guard let self, self.generation == current else { return }
                                                     self.orderOut(nil)
                                                 })
        }
    }
}

/// HUD material background, like the system volume/brightness HUD.
struct HUDBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - Move feedback

enum FeedbackHUD {
    enum Kind {
        case success(number: Int, name: String)
        case info(title: String, detail: String)
        case failure(title: String, detail: String)
    }

    private static var panel: OverlayPanel?

    static func show(_ kind: Kind, on display: Display?) {
        let p = panel ?? OverlayPanel(size: NSSize(width: 240, height: 200))
        panel = p
        let screen = display.flatMap { NSScreen.with(displayID: $0.displayID) }
        p.present(FeedbackView(kind: kind), on: screen, verticalFraction: 0.28, duration: 1.3)
    }
}

private struct FeedbackView: View {
    let kind: FeedbackHUD.Kind

    var body: some View {
        VStack(spacing: 10) {
            icon
                .font(.system(size: 52, weight: .regular))
                .symbolRenderingMode(.hierarchical)
                .frame(height: 64)
            Text(title)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }
        }
        .padding(20)
        .frame(width: 240, height: 200)
        .background(HUDBackground())
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    @ViewBuilder private var icon: some View {
        switch kind {
        case .success(let n, _):
            ZStack {
                Image(systemName: "display")
                Text("\(n)").font(.system(size: 20, weight: .bold, design: .rounded)).offset(y: -5)
            }
        case .info: Image(systemName: "checkmark.circle")
        case .failure: Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
        }
    }

    private var title: String {
        switch kind {
        case .success(let n, _): return "Display \(n)"
        case .info(let t, _), .failure(let t, _): return t
        }
    }

    private var detail: String {
        switch kind {
        case .success(_, let name): return name
        case .info(_, let d), .failure(_, let d): return d
        }
    }
}

// MARK: - Identify displays

enum IdentifyOverlay {
    private static var panels: [OverlayPanel] = []

    static func show(_ displays: [NumberedDisplay]) {
        while panels.count < displays.count { panels.append(OverlayPanel(size: NSSize(width: 300, height: 300))) }
        for (panel, nd) in zip(panels, displays) {
            let view = VStack(spacing: 4) {
                Text("\(nd.number)")
                    .font(.system(size: 150, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text(nd.display.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 300, height: 300)
            .background(HUDBackground())
            .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
            panel.present(view, on: NSScreen.with(displayID: nd.display.displayID), verticalFraction: 0.5, duration: 2.2)
        }
    }
}
