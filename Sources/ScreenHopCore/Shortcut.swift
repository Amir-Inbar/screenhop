import Foundation

/// Modifier keys of a shortcut. Stored with ScreenHop's own bit values so the
/// settings file does not depend on Carbon or AppKit constants.
public struct KeyModifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let control = KeyModifiers(rawValue: 1 << 0)
    public static let option = KeyModifiers(rawValue: 1 << 1)
    public static let shift = KeyModifiers(rawValue: 1 << 2)
    public static let command = KeyModifiers(rawValue: 1 << 3)

    /// Modifiers in the standard macOS display order: ⌃⌥⇧⌘.
    public var symbols: String {
        var s = ""
        if contains(.control) { s += "⌃" }
        if contains(.option) { s += "⌥" }
        if contains(.shift) { s += "⇧" }
        if contains(.command) { s += "⌘" }
        return s
    }

    // Carbon (HIToolbox/Events.h): cmdKey 0x100, shiftKey 0x200, optionKey 0x800, controlKey 0x1000
    public var carbonFlags: UInt32 {
        var f: UInt32 = 0
        if contains(.command) { f |= 0x100 }
        if contains(.shift) { f |= 0x200 }
        if contains(.option) { f |= 0x800 }
        if contains(.control) { f |= 0x1000 }
        return f
    }

    // Cocoa NSEvent.ModifierFlags: shift 1<<17, control 1<<18, option 1<<19, command 1<<20.
    // Also used by com.apple.symbolichotkeys. Other bits (fn, caps lock) are ignored.
    public init(cocoaFlags: UInt) {
        var m: KeyModifiers = []
        if cocoaFlags & (1 << 17) != 0 { m.insert(.shift) }
        if cocoaFlags & (1 << 18) != 0 { m.insert(.control) }
        if cocoaFlags & (1 << 19) != 0 { m.insert(.option) }
        if cocoaFlags & (1 << 20) != 0 { m.insert(.command) }
        self = m
    }
}

/// A keyboard shortcut: a virtual key code (layout-independent physical key)
/// plus modifiers.
public struct Shortcut: Codable, Hashable, Sendable, CustomStringConvertible {
    public var keyCode: UInt16
    public var modifiers: KeyModifiers

    public init(keyCode: UInt16, modifiers: KeyModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// e.g. "⌃⌥2" (US key names; the app may substitute the active layout).
    public var description: String { modifiers.symbols + KeyNames.name(for: keyCode) }

    /// ⌃⌥ + digit `n` (1–9).
    public static func controlOptionDigit(_ n: Int) -> Shortcut? {
        guard let code = KeyNames.digitKeyCodes[n] else { return nil }
        return Shortcut(keyCode: code, modifiers: [.control, .option])
    }
}

/// Names for virtual key codes (HIToolbox kVK_* values, US ANSI positions).
public enum KeyNames {
    public static let digitKeyCodes: [Int: UInt16] = [1: 18, 2: 19, 3: 20, 4: 21, 5: 23, 6: 22, 7: 26, 8: 28, 9: 25, 0: 29]
    public static let functionKeyCodes: [UInt16: Int] = [
        122: 1, 120: 2, 99: 3, 118: 4, 96: 5, 97: 6, 98: 7, 100: 8, 101: 9, 109: 10, 103: 11, 111: 12,
        105: 13, 107: 14, 113: 15, 106: 16, 64: 17, 79: 18, 80: 19, 90: 20,
    ]
    public static let leftArrow: UInt16 = 123
    public static let rightArrow: UInt16 = 124
    public static let downArrow: UInt16 = 125
    public static let upArrow: UInt16 = 126
    public static let escape: UInt16 = 53
    public static let delete: UInt16 = 51
    public static let forwardDelete: UInt16 = 117
    public static let space: UInt16 = 49

    /// Keys that are not characters; names are the same on every layout.
    public static let specialNames: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 76: "⌤", 71: "⌧",
        115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
        123: "←", 124: "→", 125: "↓", 126: "↑",
    ]

    static let characterNames: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B",
        12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4",
        22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O",
        32: "U", 33: "[", 34: "I", 35: "P", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\",
        43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 50: "`",
        65: "Keypad .", 67: "Keypad *", 69: "Keypad +", 75: "Keypad /", 78: "Keypad -", 81: "Keypad =",
        82: "Keypad 0", 83: "Keypad 1", 84: "Keypad 2", 85: "Keypad 3", 86: "Keypad 4",
        87: "Keypad 5", 88: "Keypad 6", 89: "Keypad 7", 91: "Keypad 8", 92: "Keypad 9",
    ]

    public static func isSpecial(_ keyCode: UInt16) -> Bool {
        specialNames[keyCode] != nil || functionKeyCodes[keyCode] != nil
    }

    public static func name(for keyCode: UInt16) -> String {
        if let s = specialNames[keyCode] { return s }
        if let f = functionKeyCodes[keyCode] { return "F\(f)" }
        return characterNames[keyCode] ?? "Key \(keyCode)"
    }
}

/// What a shortcut does.
public enum ShortcutAction: Hashable, Sendable, CustomStringConvertible {
    case display(Int)
    case next
    case previous

    /// Stable identifier used in the settings file.
    public var id: String {
        switch self {
        case .display(let n): return "display.\(n)"
        case .next: return "next"
        case .previous: return "previous"
        }
    }

    public init?(id: String) {
        switch id {
        case "next": self = .next
        case "previous": self = .previous
        default:
            guard id.hasPrefix("display."), let n = Int(id.dropFirst("display.".count)),
                  (1...AppSettings.maxDisplayNumber).contains(n) else { return nil }
            self = .display(n)
        }
    }

    public var moveTarget: MoveTarget {
        switch self {
        case .display(let n): return .number(n)
        case .next: return .next
        case .previous: return .previous
        }
    }

    public var title: String {
        switch self {
        case .display(let n): return "Move to Display \(n)"
        case .next: return "Move to Next Display"
        case .previous: return "Move to Previous Display"
        }
    }

    public var description: String { id }

    /// Sort order: displays by number, then next, then previous.
    public var sortKey: Int {
        switch self {
        case .display(let n): return n
        case .next: return 100
        case .previous: return 101
        }
    }
}
