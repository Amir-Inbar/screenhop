import AppKit
import CoreGraphics
import ScreenHopCore

/// Reads connected displays from CoreGraphics + AppKit. Read-only.
public final class SystemDisplays: DisplayProvider {
    public init() {}

    public func currentDisplays() -> [Display] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }

        // Mirrored displays: keep only the primary of each mirror set.
        let active = ids.prefix(Int(count)).filter { CGDisplayMirrorsDisplay($0) == kCGNullDirectDisplay }
        let screens = Dictionary(uniqueKeysWithValues: NSScreen.screens.compactMap { screen -> (CGDirectDisplayID, NSScreen)? in
            guard let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            return (CGDirectDisplayID(n.uint32Value), screen)
        })
        // AppKit uses bottom-left origin relative to the primary screen.
        let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height

        return active.map { id in
            let bounds = CGDisplayBounds(id)
            let screen = screens[id]
            var visible = bounds
            if let vf = screen?.visibleFrame {
                visible = CGRect(x: vf.minX, y: primaryHeight - vf.maxY, width: vf.width, height: vf.height)
            }
            let mode = CGDisplayCopyDisplayMode(id)
            return Display(
                displayID: id,
                uuid: Self.uuid(for: id),
                name: screen?.localizedName ?? "Display \(id)",
                bounds: bounds,
                visibleFrame: visible,
                isBuiltin: CGDisplayIsBuiltin(id) != 0,
                pixelWidth: mode?.pixelWidth ?? Int(CGDisplayPixelsWide(id)),
                pixelHeight: mode?.pixelHeight ?? Int(CGDisplayPixelsHigh(id))
            )
        }
    }

    static func uuid(for id: CGDirectDisplayID) -> String {
        guard let cfuuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue(),
              let s = CFUUIDCreateString(nil, cfuuid) as String? else {
            return "display-id-\(id)" // fallback: not stable, flagged by prefix
        }
        return s
    }
}

/// A display snapshot taken on the main thread (NSScreen is main-thread API),
/// safe to use from the background move queue. Disconnections are still
/// detected live through CoreGraphics, which is thread-safe.
public final class SnapshotDisplays: DisplayProvider {
    private let snapshot: [Display]

    public init(_ snapshot: [Display]) {
        self.snapshot = snapshot
    }

    public func currentDisplays() -> [Display] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        let active = Set(ids.prefix(Int(count)))
        return snapshot.filter { active.contains($0.displayID) }
    }
}
