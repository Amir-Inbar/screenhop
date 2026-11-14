import Foundation

/// A shortcut owned by macOS (or universally used by apps).
public struct SystemShortcut: Equatable, Sendable {
    public var name: String
    public var shortcut: Shortcut
    public init(name: String, shortcut: Shortcut) {
        self.name = name
        self.shortcut = shortcut
    }
}

public enum ShortcutIssue: Equatable, Sendable {
    /// Needs ⌃, ⌥ or ⌘ (except F13–F20).
    case needsModifier
    /// Already used by another ScreenHop action.
    case duplicate(ShortcutAction)
    /// Used by macOS (read from System Settings, or a well-known default).
    case systemConflict(String)
    /// Another app has registered it (RegisterEventHotKey failed).
    case inUseByAnotherApp
    /// ⌃⌥ is the VoiceOver modifier; only a warning, and only when VoiceOver is on.
    case voiceOverConflict

    /// Blocking issues prevent the shortcut from being saved.
    public var isBlocking: Bool {
        switch self {
        case .needsModifier, .duplicate, .systemConflict: return true
        case .inUseByAnotherApp, .voiceOverConflict: return false
        }
    }

    public var message: String {
        switch self {
        case .needsModifier: return "Add ⌃ Control, ⌥ Option, or ⌘ Command."
        case .duplicate(let a): return "Already used for “\(a.title)”."
        case .systemConflict(let name): return "Used by macOS for “\(name)”."
        case .inUseByAnotherApp: return "Another app is already using this shortcut."
        case .voiceOverConflict: return "⌃⌥ shortcuts can interfere with VoiceOver, which is on."
        }
    }
}

public enum ShortcutValidator {
    /// Shortcuts every Mac user relies on, which macOS does not list in
    /// com.apple.symbolichotkeys.
    public static let reserved: [SystemShortcut] = [
        SystemShortcut(name: "Quit App", shortcut: Shortcut(keyCode: 12, modifiers: [.command])),
        SystemShortcut(name: "Close Window", shortcut: Shortcut(keyCode: 13, modifiers: [.command])),
        SystemShortcut(name: "Hide App", shortcut: Shortcut(keyCode: 4, modifiers: [.command])),
        SystemShortcut(name: "Minimize", shortcut: Shortcut(keyCode: 46, modifiers: [.command])),
        SystemShortcut(name: "App Switcher", shortcut: Shortcut(keyCode: 48, modifiers: [.command])),
        SystemShortcut(name: "Cycle Windows", shortcut: Shortcut(keyCode: 50, modifiers: [.command])),
        SystemShortcut(name: "Enter/Exit Full Screen", shortcut: Shortcut(keyCode: 3, modifiers: [.control, .command])),
        SystemShortcut(name: "Lock Screen", shortcut: Shortcut(keyCode: 12, modifiers: [.control, .command])),
        SystemShortcut(name: "Force Quit", shortcut: Shortcut(keyCode: 53, modifiers: [.option, .command])),
        SystemShortcut(name: "Settings", shortcut: Shortcut(keyCode: 43, modifiers: [.command])),
    ]

    public static func hasRequiredModifier(_ s: Shortcut) -> Bool {
        if !s.modifiers.intersection([.control, .option, .command]).isEmpty { return true }
        if let f = KeyNames.functionKeyCodes[s.keyCode], f >= 13 { return true }
        return false
    }

    /// Issues for assigning `shortcut` to `action`. Re-assigning an action its
    /// own current shortcut is not a duplicate.
    public static func issues(for shortcut: Shortcut, action: ShortcutAction, settings: AppSettings,
                              system: [SystemShortcut], voiceOverEnabled: Bool) -> [ShortcutIssue] {
        var result: [ShortcutIssue] = []
        if !hasRequiredModifier(shortcut) { result.append(.needsModifier) }
        if let other = settings.action(for: shortcut), other != action { result.append(.duplicate(other)) }
        if let sys = (system + reserved).first(where: { $0.shortcut == shortcut }) {
            result.append(.systemConflict(sys.name))
        }
        if voiceOverEnabled, shortcut.modifiers.isSuperset(of: [.control, .option]) {
            result.append(.voiceOverConflict)
        }
        return result
    }
}

/// Parses macOS system shortcuts from the `AppleSymbolicHotKeys` dictionary of
/// the `com.apple.symbolichotkeys` preferences domain (read-only).
///
/// Format: `{"32": {enabled: 1, value: {parameters: [ascii, keyCode, cocoaFlags], type: "standard"}}}`.
/// The domain only lists shortcuts the system has written, so documented
/// macOS defaults are merged in for IDs it does not mention.
public enum SymbolicHotKeys {
    static let names: [Int: String] = [
        7: "Move focus to the menu bar", 8: "Move focus to the Dock", 9: "Move focus to active or next window",
        10: "Move focus to window toolbar", 11: "Move focus to floating window", 12: "Turn keyboard access on or off",
        13: "Change the way Tab moves focus", 27: "Move focus to next window",
        28: "Save picture of screen as a file", 29: "Copy picture of screen to the clipboard",
        30: "Save picture of selected area as a file", 31: "Copy picture of selected area to the clipboard",
        32: "Mission Control", 33: "Application windows", 36: "Show Desktop", 52: "Turn Dock hiding on/off",
        57: "Move focus to status menus", 59: "Turn VoiceOver on or off", 60: "Select the previous input source",
        61: "Select next source in Input menu", 64: "Show Spotlight search", 65: "Show Finder search window",
        79: "Move left a space", 80: "Move left a space", 81: "Move right a space", 82: "Move right a space",
        160: "Show Launchpad", 162: "Show Accessibility controls", 163: "Show Notification Center",
        175: "Turn Do Not Disturb on/off", 184: "Screenshot and recording options", 190: "Quick Note",
    ]

    /// Documented macOS defaults (id -> keyCode, cocoa flags).
    static let defaults: [Int: (UInt16, UInt)] = [
        28: (20, 0x120000), 29: (20, 0x160000), 30: (21, 0x120000), 31: (21, 0x160000), 184: (23, 0x120000),
        32: (126, 0x40000), 33: (125, 0x40000), 79: (123, 0x40000), 81: (124, 0x40000),
        60: (49, 0x40000), 61: (49, 0xC0000), 64: (49, 0x100000), 65: (49, 0x180000),
    ]

    static func name(for id: Int) -> String {
        if let n = names[id] { return n }
        if (118...133).contains(id) { return "Switch to Desktop \(id - 117)" }
        return "System shortcut \(id)"
    }

    /// - Parameter plist: the `AppleSymbolicHotKeys` dictionary (may be empty).
    public static func shortcuts(from plist: [String: Any]) -> [SystemShortcut] {
        var byID: [Int: Shortcut?] = [:]
        for (id, def) in defaults {
            byID[id] = Shortcut(keyCode: def.0, modifiers: KeyModifiers(cocoaFlags: def.1))
        }
        for (key, raw) in plist {
            guard let id = Int(key), let entry = raw as? [String: Any] else { continue }
            let enabled = (entry["enabled"] as? NSNumber)?.boolValue ?? (entry["enabled"] as? Bool) ?? false
            guard enabled,
                  let value = entry["value"] as? [String: Any],
                  let params = value["parameters"] as? [Any], params.count >= 3,
                  let code = (params[1] as? NSNumber)?.intValue ?? (params[1] as? Int),
                  let flags = (params[2] as? NSNumber)?.uintValue ?? (params[2] as? UInt),
                  code >= 0, code < 0xFFFF else {
                byID[id] = .some(nil) // explicitly disabled or without a key: not a conflict
                continue
            }
            byID[id] = Shortcut(keyCode: UInt16(code), modifiers: KeyModifiers(cocoaFlags: flags))
        }
        return byID.keys.sorted().compactMap { id in
            guard let sc = byID[id] ?? nil else { return nil }
            return SystemShortcut(name: name(for: id), shortcut: sc)
        }
    }
}
