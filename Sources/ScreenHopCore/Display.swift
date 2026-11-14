import CoreGraphics

/// A snapshot of one connected physical display.
///
/// All rectangles use the *global top-left-origin* coordinate space shared by
/// CoreGraphics (`CGDisplayBounds`) and the Accessibility API (`AXPosition`).
public struct Display: Equatable, Sendable, CustomStringConvertible {
    /// Session-scoped CoreGraphics ID. NOT stable across reconnects/reboots.
    public var displayID: UInt32
    /// Stable identifier (`CGDisplayCreateUUIDFromDisplayID`). Use for persistence.
    public var uuid: String
    public var name: String
    /// Full display area.
    public var bounds: CGRect
    /// Usable area excluding the menu bar and Dock.
    public var visibleFrame: CGRect
    public var isBuiltin: Bool
    public var pixelWidth: Int
    public var pixelHeight: Int

    public init(displayID: UInt32, uuid: String, name: String, bounds: CGRect,
                visibleFrame: CGRect? = nil, isBuiltin: Bool,
                pixelWidth: Int = 0, pixelHeight: Int = 0) {
        self.displayID = displayID
        self.uuid = uuid
        self.name = name
        self.bounds = bounds
        self.visibleFrame = visibleFrame ?? bounds
        self.isBuiltin = isBuiltin
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
    }

    public var description: String {
        let w: Int = Int(bounds.width)
        let h: Int = Int(bounds.height)
        let kind: String = isBuiltin ? "built-in" : "external"
        return name + " [" + uuid + "] " + String(w) + "x" + String(h) + " " + kind
    }
}

/// A display with its user-facing number ("Display 1", "Display 2", ...).
public struct NumberedDisplay: Equatable, Sendable {
    public var number: Int
    public var display: Display
}

/// Supplies the currently connected displays.
public protocol DisplayProvider: AnyObject {
    func currentDisplays() -> [Display]
}
