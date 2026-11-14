import AppKit
import ServiceManagement

/// Launch at login through `SMAppService.mainApp` (macOS 13+). macOS owns the
/// state; the user can also change it in System Settings > General > Login Items.
public enum LaunchAtLogin {
    public enum State: Equatable {
        case enabled, disabled, requiresApproval, unavailable
    }

    public static var state: State {
        switch SMAppService.mainApp.status {
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        case .notRegistered: return .disabled
        case .notFound: return Bundle.main.bundleIdentifier == nil ? .unavailable : .disabled
        @unknown default: return .disabled
        }
    }

    /// Returns an error message, or nil on success.
    public static func set(_ enabled: Bool) -> String? {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    public static func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

public enum SystemSettingsLinks {
    public static func openAccessibility() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

public extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber).map { CGDirectDisplayID($0.uint32Value) }
    }

    static func with(displayID: CGDirectDisplayID) -> NSScreen? {
        screens.first { $0.displayID == displayID }
    }
}
