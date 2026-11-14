import Foundation

/// Everything ScreenHop persists. Launch-at-login is not stored here (macOS
/// owns that state via SMAppService).
public struct AppSettings: Equatable, Sendable {
    public static let currentSchema = 1
    public static let maxDisplayNumber = 9

    public var schemaVersion = AppSettings.currentSchema
    public var isEnabled = true
    public var showMoveFeedback = true
    /// action id -> shortcut
    public var bindings: [String: Shortcut] = [:]
    /// display UUID -> user-facing number
    public var displayNumbers: [String: Int] = [:]
    /// display UUID -> last known name (to list disconnected displays)
    public var displayNames: [String: String] = [:]

    public init() {}

    /// Proposed defaults: ⌃⌥1, ⌃⌥2, ⌃⌥3. Next/previous are left unbound because
    /// ⌃⌥←/→ are VoiceOver navigation keys and common window-manager keys.
    /// Defaults that conflict with a known system shortcut are not bound.
    public static func defaults(system: [SystemShortcut] = []) -> AppSettings {
        var s = AppSettings()
        for n in 1...3 {
            guard let sc = Shortcut.controlOptionDigit(n) else { continue }
            if system.contains(where: { $0.shortcut == sc }) { continue }
            s.bindings[ShortcutAction.display(n).id] = sc
        }
        return s
    }

    // MARK: Shortcuts

    public func shortcut(for action: ShortcutAction) -> Shortcut? { bindings[action.id] }

    public mutating func setShortcut(_ shortcut: Shortcut?, for action: ShortcutAction) {
        bindings[action.id] = shortcut
    }

    public func action(for shortcut: Shortcut) -> ShortcutAction? {
        bindings.filter { $0.value == shortcut }.keys.sorted().compactMap(ShortcutAction.init(id:)).first
    }

    /// Valid (action, shortcut) pairs, in display order.
    public var activeBindings: [(ShortcutAction, Shortcut)] {
        bindings.compactMap { id, sc in ShortcutAction(id: id).map { ($0, sc) } }
            .sorted { $0.0.sortKey < $1.0.sortKey }
    }

    // MARK: Displays

    /// Records names and current numbers of connected displays so numbers
    /// survive disconnect/reconnect.
    public mutating func remember(_ displays: [Display]) {
        for nd in DisplayResolver.assign(displays, saved: displayNumbers) {
            displayNames[nd.display.uuid] = nd.display.name
            displayNumbers[nd.display.uuid] = nd.number
        }
    }

    /// Gives `uuid` the number `n`. A connected display currently showing `n`
    /// takes `uuid`'s previous number (swap), so connected numbers stay unique.
    public mutating func setDisplayNumber(_ n: Int, for uuid: String, connected: [Display]) {
        guard (1...Self.maxDisplayNumber).contains(n) else { return }
        let resolved = DisplayResolver.assign(connected, saved: displayNumbers)
        for nd in resolved { displayNumbers[nd.display.uuid] = nd.number }
        let old = resolved.first { $0.display.uuid == uuid }?.number ?? displayNumbers[uuid]
        if let other = resolved.first(where: { $0.number == n && $0.display.uuid != uuid }), let old {
            displayNumbers[other.display.uuid] = old
        }
        displayNumbers[uuid] = n
    }

    public mutating func forgetDisplay(_ uuid: String) {
        displayNumbers[uuid] = nil
        displayNames[uuid] = nil
    }

    // MARK: Validation

    /// Drops anything invalid: unknown actions, shortcuts without a real
    /// modifier, duplicate shortcuts (first action id in sort order wins), and
    /// out-of-range display numbers.
    public func sanitized() -> (AppSettings, [String]) {
        var s = self
        var warnings: [String] = []
        var seen: [Shortcut: String] = [:]
        s.bindings = [:]
        for id in bindings.keys.sorted() {
            guard let sc = bindings[id] else { continue }
            guard ShortcutAction(id: id) != nil else { warnings.append("Ignored unknown action '\(id)'."); continue }
            guard ShortcutValidator.hasRequiredModifier(sc) else { warnings.append("Ignored \(sc) for '\(id)': needs ⌃, ⌥ or ⌘."); continue }
            if let first = seen[sc] { warnings.append("Ignored duplicate \(sc) for '\(id)' (already used by '\(first)')."); continue }
            seen[sc] = id
            s.bindings[id] = sc
        }
        s.displayNumbers = displayNumbers.filter { (1...Self.maxDisplayNumber).contains($0.value) }
        if s.displayNumbers.count != displayNumbers.count { warnings.append("Ignored out-of-range display numbers.") }
        s.schemaVersion = Self.currentSchema
        return (s, warnings)
    }
}

// MARK: - Coding (tolerant: missing keys fall back to defaults)

extension AppSettings: Codable {
    enum CodingKeys: String, CodingKey {
        case schemaVersion, isEnabled, showMoveFeedback, bindings, displayNumbers, displayNames
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? Self.currentSchema
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        showMoveFeedback = try c.decodeIfPresent(Bool.self, forKey: .showMoveFeedback) ?? true
        bindings = try c.decodeIfPresent([String: Shortcut].self, forKey: .bindings) ?? [:]
        displayNumbers = try c.decodeIfPresent([String: Int].self, forKey: .displayNumbers) ?? [:]
        displayNames = try c.decodeIfPresent([String: String].self, forKey: .displayNames) ?? [:]
    }

    public func encoded() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try e.encode(self)
    }

    /// Decodes and sanitizes. Returns nil if the data is not valid settings JSON.
    public static func decode(_ data: Data) -> (AppSettings, [String])? {
        guard let raw = try? JSONDecoder().decode(AppSettings.self, from: data) else { return nil }
        return raw.sanitized()
    }
}
