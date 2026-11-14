import AppKit
import ApplicationServices
import ScreenHopCore

/// Public Accessibility attribute for native Full Screen. It has no named
/// constant in the SDK headers, but it is the documented attribute name
/// exposed by AppKit windows (also used by Hammerspoon's setFullScreen).
let kAXFullScreen = "AXFullScreen" as CFString

/// A window controlled through the public Accessibility API.
public final class AXWindow: WindowHandle {
    public let element: AXUIElement
    public let pid: pid_t
    public let appName: String

    init(element: AXUIElement, pid: pid_t, appName: String) {
        self.element = element
        self.pid = pid
        self.appName = appName
        // Never let an unresponsive app hang ScreenHop for long.
        AXUIElementSetMessagingTimeout(element, 1.0)
    }

    public func isFullScreen() throws -> Bool {
        let value = try copy(kAXFullScreen)
        guard let b = value as? Bool else { return false }
        return b
    }

    public func canToggleFullScreen() -> Bool {
        var settable = DarwinBoolean(false)
        let err = AXUIElementIsAttributeSettable(element, kAXFullScreen, &settable)
        return err == .success && settable.boolValue
    }

    public func setFullScreen(_ value: Bool) throws {
        try check(AXUIElementSetAttributeValue(element, kAXFullScreen, (value ? kCFBooleanTrue : kCFBooleanFalse)!))
    }

    public func frame() throws -> CGRect {
        let posValue = try copy(kAXPositionAttribute as CFString)
        let sizeValue = try copy(kAXSizeAttribute as CFString)
        var pos = CGPoint.zero
        var size = CGSize.zero
        guard CFGetTypeID(posValue) == AXValueGetTypeID(), CFGetTypeID(sizeValue) == AXValueGetTypeID(),
              AXValueGetValue(posValue as! AXValue, .cgPoint, &pos),
              AXValueGetValue(sizeValue as! AXValue, .cgSize, &size) else {
            throw WindowError.accessibility(AXError.illegalArgument.rawValue)
        }
        return CGRect(origin: pos, size: size)
    }

    /// Position, then size, then position again: when crossing displays of
    /// different sizes, apps may clamp the size against the *old* display.
    public func setFrame(_ frame: CGRect) throws {
        var origin = frame.origin
        var size = frame.size
        guard let pos = AXValueCreate(.cgPoint, &origin), let sz = AXValueCreate(.cgSize, &size) else {
            throw WindowError.accessibility(AXError.illegalArgument.rawValue)
        }
        try check(AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, pos))
        try check(AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sz))
        try check(AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, pos))
    }

    public func focus() {
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue)
        NSRunningApplication(processIdentifier: pid)?.activate()
    }

    public func subrole() -> String? {
        try? copy(kAXSubroleAttribute as CFString) as? String
    }

    // MARK: - Helpers

    private func copy(_ attribute: CFString) throws -> CFTypeRef {
        var value: CFTypeRef?
        try check(AXUIElementCopyAttributeValue(element, attribute, &value))
        guard let value else { throw WindowError.accessibility(AXError.noValue.rawValue) }
        return value
    }

    private func check(_ err: AXError) throws {
        switch err {
        case .success: return
        case .invalidUIElement: throw WindowError.windowLost
        default: throw WindowError.accessibility(err.rawValue)
        }
    }
}

public enum FocusedWindowError: Error, CustomStringConvertible {
    case noFrontmostApp
    case ownProcess
    case noFocusedWindow(String)
    case unsupportedWindow(String, subrole: String?)

    public var description: String {
        switch self {
        case .noFrontmostApp: return "No frontmost application."
        case .ownProcess: return "The frontmost app is ScreenHop itself; focus another window."
        case .noFocusedWindow(let app): return "\(app) has no focused window (or it is not accessible)."
        case .unsupportedWindow(let app, let s): return "\(app)'s focused element is not a standard window (subrole: \(s ?? "none"))."
        }
    }
}

public enum FocusedWindow {
    /// The focused standard window of the frontmost application. Never
    /// returns windows of other apps, dialogs, sheets, or panels.
    /// - Parameter frontmost: capture on the main thread and pass in when
    ///   calling from a background queue.
    public static func current(frontmost: NSRunningApplication? = NSWorkspace.shared.frontmostApplication) throws -> AXWindow {
        guard let app = frontmost else { throw FocusedWindowError.noFrontmostApp }
        if app.processIdentifier == ProcessInfo.processInfo.processIdentifier { throw FocusedWindowError.ownProcess }
        let name = app.localizedName ?? app.bundleIdentifier ?? "pid \(app.processIdentifier)"
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 1.0)

        var value: CFTypeRef?
        var err = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &value)
        if err != .success || value == nil {
            err = AXUIElementCopyAttributeValue(appElement, kAXMainWindowAttribute as CFString, &value)
        }
        guard err == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            throw FocusedWindowError.noFocusedWindow(name)
        }
        let window = AXWindow(element: value as! AXUIElement, pid: app.processIdentifier, appName: name)
        let subrole = window.subrole()
        guard subrole == (kAXStandardWindowSubrole as String) else {
            throw FocusedWindowError.unsupportedWindow(name, subrole: subrole)
        }
        return window
    }
}

public enum AccessibilityPermission {
    /// Whether this process is trusted. With `prompt`, macOS shows its
    /// standard permission dialog (it never grants anything by itself).
    public static func isTrusted(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }
}
