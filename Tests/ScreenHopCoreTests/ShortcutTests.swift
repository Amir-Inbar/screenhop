import Foundation
import Testing
@testable import ScreenHopCore

let ctrlOpt2 = Shortcut.controlOptionDigit(2)!

@Suite("Shortcut model")
struct ShortcutModelTests {
    @Test func displayStrings() {
        #expect(ctrlOpt2.description == "⌃⌥2")
        #expect(Shortcut(keyCode: KeyNames.rightArrow, modifiers: [.command, .shift, .option, .control]).description == "⌃⌥⇧⌘→")
        #expect(Shortcut(keyCode: 105, modifiers: []).description == "F13")
        #expect(Shortcut(keyCode: 0, modifiers: [.command]).description == "⌘A")
    }

    @Test func modifierConversions() {
        let m: KeyModifiers = [.control, .option]
        #expect(m.carbonFlags == 0x1000 | 0x800)
        #expect(KeyModifiers(cocoaFlags: 0x840000) == [.control]) // ⌃ + fn (arrow keys), fn ignored
        #expect(KeyModifiers(cocoaFlags: 0x1E0000) == [.shift, .control, .option, .command])
    }

    @Test func actionIDsRoundTrip() {
        for a in [ShortcutAction.display(1), .display(9), .next, .previous] {
            #expect(ShortcutAction(id: a.id) == a)
        }
        #expect(ShortcutAction(id: "display.0") == nil)
        #expect(ShortcutAction(id: "display.10") == nil)
        #expect(ShortcutAction(id: "rm -rf") == nil)
    }
}

@Suite("Settings")
struct SettingsTests {
    @Test func defaultsBindNumbersOnly() {
        let s = AppSettings.defaults()
        #expect(s.shortcut(for: .display(1))?.description == "⌃⌥1")
        #expect(s.shortcut(for: .display(3))?.description == "⌃⌥3")
        #expect(s.shortcut(for: .next) == nil)
        #expect(s.shortcut(for: .previous) == nil)
        #expect(s.isEnabled && s.showMoveFeedback)
    }

    @Test func defaultsSkipKnownConflicts() {
        let s = AppSettings.defaults(system: [SystemShortcut(name: "Custom", shortcut: ctrlOpt2)])
        #expect(s.shortcut(for: .display(2)) == nil)
        #expect(s.shortcut(for: .display(1)) != nil)
    }

    @Test func roundTripPersistence() throws {
        var s = AppSettings.defaults()
        s.isEnabled = false
        s.setShortcut(Shortcut(keyCode: KeyNames.rightArrow, modifiers: [.control, .option, .command]), for: .next)
        s.displayNumbers = ["RIGHT": 2]
        s.displayNames = ["RIGHT": "Studio Display"]
        let decoded = AppSettings.decode(try s.encoded())
        #expect(decoded?.0 == s)
        #expect(decoded?.1.isEmpty == true)
    }

    @Test func corruptDataIsRejected() {
        #expect(AppSettings.decode(Data("not json".utf8)) == nil)
        #expect(AppSettings.decode(Data("[1,2]".utf8)) == nil)
    }

    @Test func missingKeysFallBackToDefaults() {
        let s = AppSettings.decode(Data("{}".utf8))?.0
        #expect(s?.isEnabled == true)
        #expect(s?.bindings.isEmpty == true)
    }

    @Test func invalidEntriesAreSanitized() throws {
        let json = """
        {"bindings": {
            "display.1": {"keyCode": 18, "modifiers": 3},
            "display.2": {"keyCode": 18, "modifiers": 3},
            "display.3": {"keyCode": 20, "modifiers": 4},
            "bogus": {"keyCode": 1, "modifiers": 1}
         },
         "displayNumbers": {"A": 0, "B": 2, "C": 42}}
        """
        let (s, warnings) = try #require(AppSettings.decode(Data(json.utf8)))
        #expect(s.bindings.keys.sorted() == ["display.1"]) // duplicate, shift-only, unknown dropped
        #expect(s.displayNumbers == ["B": 2])
        #expect(warnings.count == 4)
    }

    @Test func rememberPersistsResolvedNumbers() {
        var s = AppSettings()
        s.remember([builtin, rightMonitor])
        #expect(s.displayNumbers == ["BUILTIN": 1, "RIGHT": 2])
        #expect(s.displayNames["RIGHT"] == "Right")
        // A new monitor later does not renumber the right one.
        s.remember([builtin, leftMonitor, rightMonitor])
        #expect(s.displayNumbers == ["BUILTIN": 1, "RIGHT": 2, "LEFT": 3])
    }

    @Test func setDisplayNumberSwapsWithConnectedHolder() {
        var s = AppSettings()
        s.remember([builtin, rightMonitor])
        s.setDisplayNumber(1, for: "RIGHT", connected: [builtin, rightMonitor])
        #expect(s.displayNumbers == ["RIGHT": 1, "BUILTIN": 2])
        let n = DisplayResolver.assign([builtin, rightMonitor], saved: s.displayNumbers)
        #expect(n.map(\.display.uuid) == ["RIGHT", "BUILTIN"])
    }

    @Test func setDisplayNumberToFreeNumber() {
        var s = AppSettings()
        s.setDisplayNumber(5, for: "RIGHT", connected: [builtin, rightMonitor])
        #expect(s.displayNumbers == ["BUILTIN": 1, "RIGHT": 5])
        s.setDisplayNumber(0, for: "RIGHT", connected: [builtin, rightMonitor]) // invalid: ignored
        #expect(s.displayNumbers["RIGHT"] == 5)
    }

    @Test func forgetDisplay() {
        var s = AppSettings()
        s.remember([builtin, rightMonitor])
        s.forgetDisplay("RIGHT")
        #expect(s.displayNumbers["RIGHT"] == nil)
        #expect(s.displayNames["RIGHT"] == nil)
    }
}

@Suite("ShortcutValidator")
struct ShortcutValidatorTests {
    let settings = AppSettings.defaults()

    func issues(_ s: Shortcut, _ a: ShortcutAction, system: [SystemShortcut] = [], voiceOver: Bool = false) -> [ShortcutIssue] {
        ShortcutValidator.issues(for: s, action: a, settings: settings, system: system, voiceOverEnabled: voiceOver)
    }

    @Test func detectsDuplicateWithinScreenHop() {
        #expect(issues(ctrlOpt2, .display(4)) == [.duplicate(.display(2))])
    }

    @Test func reassigningOwnShortcutIsFine() {
        #expect(issues(ctrlOpt2, .display(2)).isEmpty)
    }

    @Test func requiresModifier() {
        #expect(issues(Shortcut(keyCode: 19, modifiers: []), .display(5)).contains(.needsModifier))
        #expect(issues(Shortcut(keyCode: 19, modifiers: [.shift]), .display(5)).contains(.needsModifier))
        #expect(issues(Shortcut(keyCode: 105, modifiers: []), .display(5)).isEmpty) // F13 alone is OK
        #expect(issues(Shortcut(keyCode: 122, modifiers: []), .display(5)).contains(.needsModifier)) // F1 is not
    }

    @Test func detectsSystemAndReservedConflicts() {
        let mc = SystemShortcut(name: "Mission Control", shortcut: Shortcut(keyCode: KeyNames.upArrow, modifiers: [.control]))
        #expect(issues(mc.shortcut, .next, system: [mc]) == [.systemConflict("Mission Control")])
        #expect(issues(Shortcut(keyCode: 12, modifiers: [.command]), .next) == [.systemConflict("Quit App")])
    }

    @Test func voiceOverWarningOnlyWhenEnabledAndNonBlocking() {
        let s = Shortcut(keyCode: 22, modifiers: [.control, .option])
        #expect(issues(s, .display(6)).isEmpty)
        #expect(issues(s, .display(6), voiceOver: true) == [.voiceOverConflict])
        #expect(!ShortcutIssue.voiceOverConflict.isBlocking)
        #expect(ShortcutIssue.duplicate(.next).isBlocking)
    }
}

@Suite("SymbolicHotKeys")
struct SymbolicHotKeysTests {
    @Test func defaultsWhenPlistEmpty() {
        let all = SymbolicHotKeys.shortcuts(from: [:])
        #expect(all.contains(SystemShortcut(name: "Mission Control", shortcut: Shortcut(keyCode: 126, modifiers: [.control]))))
        #expect(all.contains(SystemShortcut(name: "Show Spotlight search", shortcut: Shortcut(keyCode: 49, modifiers: [.command]))))
    }

    @Test func plistOverridesDefaultsAndDisables() {
        let plist: [String: Any] = [
            "64": ["enabled": false, "value": ["parameters": [32, 49, 1048576], "type": "standard"]],
            "32": ["enabled": true, "value": ["parameters": [65535, 18, 786432], "type": "standard"]], // ⌃⌥1
            "118": ["enabled": true, "value": ["parameters": [65535, 18, 262144], "type": "standard"]], // ⌃1
            "999": ["enabled": true, "value": ["parameters": [65535, 65535, 0], "type": "standard"]], // no key
            "junk": "x",
        ]
        let all = SymbolicHotKeys.shortcuts(from: plist)
        #expect(!all.contains { $0.name == "Show Spotlight search" })
        #expect(all.contains(SystemShortcut(name: "Mission Control", shortcut: Shortcut(keyCode: 18, modifiers: [.control, .option]))))
        #expect(all.contains(SystemShortcut(name: "Switch to Desktop 1", shortcut: Shortcut(keyCode: 18, modifiers: [.control]))))
        #expect(!all.contains { $0.name == "System shortcut 999" })
    }
}

/// File IO happens only in a fresh fixture directory inside the workspace's
/// git-ignored .build-local/, validated by PathGuard first. Nothing is deleted.
@Suite("SettingsStore")
struct SettingsStoreTests {
    static func fixtureDirectory() throws -> URL {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let marker = root.appendingPathComponent(".screenhop-workspace")
        try #require(FileManager.default.fileExists(atPath: marker.path), "not running inside the ScreenHop workspace")
        let guardian = try PathGuard(workspaceRoot: root.path, home: NSHomeDirectory())
        let candidate = root.appendingPathComponent(".build-local/test-fixtures/settings-\(UUID().uuidString)").path
        guard case .success(let safe) = guardian.validateDestination(candidate) else {
            Issue.record("fixture path rejected: \(candidate)")
            throw CancellationError()
        }
        return URL(fileURLWithPath: safe, isDirectory: true)
    }

    @Test func firstRunThenSaveAndReload() throws {
        let store = SettingsStore(directory: try Self.fixtureDirectory())
        let first = store.load()
        #expect(first.isFirstRun)
        var s = first.settings
        s.showMoveFeedback = false
        try store.save(s)
        let again = store.load()
        #expect(!again.isFirstRun)
        #expect(again.settings == s)
    }

    @Test func corruptFileIsKeptAsBackup() throws {
        let dir = try Self.fixtureDirectory()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("{broken".utf8).write(to: dir.appendingPathComponent("settings.json"))
        let result = SettingsStore(directory: dir).load()
        #expect(result.settings == AppSettings.defaults())
        #expect(result.warnings.count == 1)
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(files.contains { $0.hasPrefix("settings.corrupt-") })
        #expect(!files.contains("settings.json"))
    }
}
