import AppKit
import Combine
import ScreenHopCore
import ScreenHopMac

enum SettingsPage: String, CaseIterable, Identifiable {
    case displays, shortcuts, general, about
    var id: String { rawValue }
}

/// Central state for the menu bar app and the settings window.
/// Used on the main thread only; moves run on a background queue.
final class AppModel: ObservableObject {
    @Published private(set) var settings: AppSettings
    @Published private(set) var displays: [NumberedDisplay] = []
    @Published private(set) var accessibilityTrusted = false
    @Published private(set) var launchAtLogin: LaunchAtLogin.State = .disabled
    @Published var launchAtLoginError: String?
    @Published private(set) var recordingAction: ShortcutAction?
    @Published private(set) var liveModifiers: KeyModifiers = []
    @Published private(set) var messages: [ShortcutAction: ShortcutIssue] = [:]
    @Published private(set) var registrationFailures: Set<ShortcutAction> = []
    @Published private(set) var storageWarning: String?
    @Published var selectedDisplayUUID: String?
    @Published var page: SettingsPage = .displays

    let isFirstRun: Bool
    let settingsFileURL: URL?
    var onNeedsAttention: (() -> Void)?

    private let store: SettingsStore?
    private let systemDisplays = SystemDisplays()
    private var hotKeys: HotKeyCenter!
    private let moveQueue = DispatchQueue(label: "io.github.screenhop.move", qos: .userInitiated)
    private var moveInFlight = false
    private var systemShortcuts: [SystemShortcut] = []
    private var keyMonitor: Any?
    private var pollTimer: Timer?

    init() {
        systemShortcuts = SystemShortcutReader.current()
        let directory = Self.settingsDirectory()
        store = directory.map(SettingsStore.init(directory:))
        settingsFileURL = store?.fileURL
        let system = systemShortcuts
        if let store {
            let result = store.load(defaults: { AppSettings.defaults(system: system) })
            settings = result.settings
            isFirstRun = result.isFirstRun
            if !result.warnings.isEmpty { storageWarning = result.warnings.joined(separator: " ") }
        } else {
            settings = AppSettings.defaults(system: system)
            isFirstRun = true
            storageWarning = "Settings can't be saved: the settings location failed validation."
        }

        hotKeys = HotKeyCenter { [weak self] action in self?.perform(action) }
        refreshDisplays()
        applyHotKeys()
        refreshSystemState()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.refreshDisplays() }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.refreshSystemState() }
    }

    /// The installed app uses ~/Library/Application Support/ScreenHop. A
    /// development bundle (built by scripts/dev.sh) stores settings inside the
    /// workspace instead, validated by PathGuard; fails closed (no saving).
    static func settingsDirectory() -> URL? {
        let info = Bundle.main.infoDictionary ?? [:]
        if let dev = info["ScreenHopDevSettingsDirectory"] as? String {
            guard let root = info["ScreenHopDevWorkspaceRoot"] as? String,
                  let pathGuard = try? PathGuard(workspaceRoot: root, home: NSHomeDirectory()),
                  case .success(let safe) = pathGuard.validateDestination(dev) else { return nil }
            return URL(fileURLWithPath: safe, isDirectory: true)
        }
        return SettingsStore.defaultDirectory()
    }

    var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let v = info["ScreenHopReleaseLabel"] as? String ?? info["CFBundleShortVersionString"] as? String ?? "dev"
        let b = info["CFBundleVersion"] as? String
        return b.map { "\(v) (\($0))" } ?? v
    }

    // MARK: - System state

    func refreshSystemState() {
        let trusted = AccessibilityPermission.isTrusted(prompt: false)
        if trusted != accessibilityTrusted { accessibilityTrusted = trusted }
        let login = LaunchAtLogin.state
        if login != launchAtLogin { launchAtLogin = login }
    }

    func refreshDisplays() {
        let current = systemDisplays.currentDisplays()
        var updated = settings
        updated.remember(current)
        if updated != settings { settings = updated; save() }
        displays = DisplayResolver.assign(current, saved: settings.displayNumbers)
        if selectedDisplayUUID == nil || !displays.contains(where: { $0.display.uuid == selectedDisplayUUID }) {
            selectedDisplayUUID = displays.first?.display.uuid
        }
    }

    var selectedDisplay: NumberedDisplay? {
        displays.first { $0.display.uuid == selectedDisplayUUID }
    }

    /// Displays with a saved number that are not connected right now.
    var rememberedDisplays: [(uuid: String, name: String, number: Int)] {
        let connected = Set(displays.map(\.display.uuid))
        return settings.displayNumbers
            .filter { !connected.contains($0.key) }
            .map { (uuid: $0.key, name: settings.displayNames[$0.key] ?? "Unknown display", number: $0.value) }
            .sorted { ($0.number, $0.name) < ($1.number, $1.name) }
    }

    /// Display numbers that get a row on the Shortcuts page.
    var shortcutDisplayNumbers: [Int] {
        let bound = settings.activeBindings.compactMap { action, _ -> Int? in
            if case .display(let n) = action { return n }
            return nil
        }
        let top = max(3, displays.map(\.number).max() ?? 0, bound.max() ?? 0)
        return Array(1...min(top, AppSettings.maxDisplayNumber))
    }

    func connectedDisplay(number: Int) -> NumberedDisplay? {
        displays.first { $0.number == number }
    }

    // MARK: - Settings mutations

    private func save() {
        guard let store else { return }
        do { try store.save(settings) } catch { storageWarning = "Couldn't save settings: \(error.localizedDescription)" }
    }

    private func update(_ change: (inout AppSettings) -> Void) {
        var s = settings
        change(&s)
        guard s != settings else { return }
        settings = s
        save()
    }

    func setEnabled(_ on: Bool) {
        update { $0.isEnabled = on }
        applyHotKeys()
    }

    func setShowFeedback(_ on: Bool) { update { $0.showMoveFeedback = on } }

    func setLaunchAtLogin(_ on: Bool) {
        launchAtLoginError = LaunchAtLogin.set(on)
        refreshSystemState()
    }

    func setDisplayNumber(_ n: Int, for uuid: String) {
        update { $0.setDisplayNumber(n, for: uuid, connected: displays.map(\.display)) }
        displays = DisplayResolver.assign(displays.map(\.display), saved: settings.displayNumbers)
    }

    func forgetDisplay(_ uuid: String) { update { $0.forgetDisplay(uuid) } }

    func resetShortcuts() {
        endRecording()
        let defaults = AppSettings.defaults(system: SystemShortcutReader.current())
        update { $0.bindings = defaults.bindings }
        messages = [:]
        applyHotKeys()
    }

    func restoreAllDefaults() {
        endRecording()
        var fresh = AppSettings.defaults(system: SystemShortcutReader.current())
        fresh.remember(systemDisplays.currentDisplays())
        settings = fresh
        save()
        if launchAtLogin == .enabled { launchAtLoginError = LaunchAtLogin.set(false) }
        messages = [:]
        refreshDisplays()
        applyHotKeys()
        refreshSystemState()
    }

    // MARK: - Shortcuts

    func displayString(_ s: Shortcut) -> String { KeyboardLayout.displayString(s) }

    /// Validates and saves. Blocking issues reject the shortcut.
    @discardableResult
    func setShortcut(_ shortcut: Shortcut, for action: ShortcutAction) -> Bool {
        let issues = ShortcutValidator.issues(for: shortcut, action: action, settings: settings, system: systemShortcuts,
                                              voiceOverEnabled: NSWorkspace.shared.isVoiceOverEnabled)
        if let blocking = issues.first(where: \.isBlocking) {
            messages[action] = blocking
            NSSound.beep()
            return false
        }
        update { $0.setShortcut(shortcut, for: action) }
        messages[action] = issues.first
        applyHotKeys()
        return true
    }

    func clearShortcut(_ action: ShortcutAction) {
        update { $0.setShortcut(nil, for: action) }
        messages[action] = nil
        applyHotKeys()
    }

    func issue(for action: ShortcutAction) -> ShortcutIssue? {
        if let m = messages[action] { return m }
        if registrationFailures.contains(action) { return .inUseByAnotherApp }
        return nil
    }

    private func applyHotKeys() {
        guard settings.isEnabled, recordingAction == nil else {
            hotKeys.unregisterAll()
            return
        }
        let failed = Set(hotKeys.register(settings.activeBindings))
        if failed != registrationFailures { registrationFailures = failed }
    }

    // MARK: - Recording

    func beginRecording(_ action: ShortcutAction) {
        endRecording()
        systemShortcuts = SystemShortcutReader.current() // pick up changes made in System Settings
        recordingAction = action
        messages[action] = nil
        liveModifiers = []
        applyHotKeys() // pauses global shortcuts so pressing an existing one records it
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            return self.handleRecording(event)
        }
    }

    func endRecording() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        guard recordingAction != nil else { return }
        recordingAction = nil
        liveModifiers = []
        applyHotKeys()
    }

    private func handleRecording(_ event: NSEvent) -> NSEvent? {
        guard let action = recordingAction else { return event }
        let mods = KeyModifiers(cocoaFlags: event.modifierFlags.rawValue)
        if event.type == .flagsChanged {
            liveModifiers = mods
            return nil
        }
        if event.isARepeat { return nil }
        if mods.isEmpty && event.keyCode == KeyNames.escape {
            endRecording()
            return nil
        }
        if mods.isEmpty && (event.keyCode == KeyNames.delete || event.keyCode == KeyNames.forwardDelete) {
            endRecording()
            clearShortcut(action)
            return nil
        }
        endRecording()
        setShortcut(Shortcut(keyCode: event.keyCode, modifiers: mods), for: action)
        return nil
    }

    // MARK: - Moving windows

    func perform(_ action: ShortcutAction) {
        guard settings.isEnabled else { return }
        guard accessibilityTrusted || AccessibilityPermission.isTrusted(prompt: false) else {
            FeedbackHUD.show(.failure(title: "Permission Needed", detail: "Allow ScreenHop in Accessibility settings."), on: nil)
            onNeedsAttention?()
            return
        }
        guard !moveInFlight else { return } // ignore presses while a move is running
        moveInFlight = true

        let snapshot = systemDisplays.currentDisplays()
        let saved = settings.displayNumbers
        let frontmost = NSWorkspace.shared.frontmostApplication
        let target = action.moveTarget

        moveQueue.async { [weak self] in
            let provider = SnapshotDisplays(snapshot)
            let outcome: Result<MoveReport, Error>
            do {
                let window = try FocusedWindow.current(frontmost: frontmost)
                let engine = MoveEngine(displays: provider, savedAssignments: { saved })
                outcome = .success(engine.move(window, to: target))
            } catch {
                outcome = .failure(error)
            }
            DispatchQueue.main.async { self?.finishMove(outcome, numbered: DisplayResolver.assign(snapshot, saved: saved)) }
        }
    }

    private func finishMove(_ outcome: Result<MoveReport, Error>, numbered: [NumberedDisplay]) {
        moveInFlight = false
        // Failures are always reported; the "Show Move Feedback" setting only
        // controls the confirmation shown after a successful move.
        switch outcome {
        case .failure(let error):
            FeedbackHUD.show(.failure(title: "Can't Move Window", detail: Self.describe(error)), on: nil)
        case .success(let report):
            let dest = numbered.first { $0.number == report.targetNumber }
            switch report.outcome {
            case .moved:
                guard settings.showMoveFeedback else { return }
                FeedbackHUD.show(.success(number: dest?.number ?? 0, name: dest?.display.name ?? ""), on: dest?.display)
            case .alreadyOnTarget:
                guard settings.showMoveFeedback else { return }
                FeedbackHUD.show(.info(title: "Already on Display \(dest?.number ?? 0)", detail: dest?.display.name ?? ""), on: dest?.display)
            case .failed(let failure, _):
                FeedbackHUD.show(.failure(title: "Can't Move Window", detail: Self.describe(failure)), on: nil)
            }
        }
    }

    static func describe(_ error: Error) -> String {
        guard let e = error as? FocusedWindowError else { return "Something went wrong. Try again." }
        switch e {
        case .noFrontmostApp: return "No app is active. Click a window, then try again."
        case .ownProcess: return "Click the window you want to move, then press the shortcut."
        case .noFocusedWindow(let app): return "\(app) has no window that can be moved."
        case .unsupportedWindow(let app, _): return "Only regular windows can be moved, not \(app)'s dialogs or panels."
        }
    }

    static func describe(_ f: MoveFailure) -> String {
        switch f {
        case .noDisplays: return "No displays were found."
        case .windowOffscreen: return "The window isn't on any display."
        case .targetDisplayNotFound(.number(let n)): return "Display \(n) isn't connected."
        case .targetDisplayNotFound: return "There's no other display."
        case .unsupportedWindow: return "This app doesn't allow moving its Full Screen window."
        case .fullScreenExitTimedOut: return "The app didn't leave Full Screen in time."
        case .moveNotVerified: return "The app didn't accept the new position."
        case .fullScreenRestoreTimedOut: return "Moved, but Full Screen couldn't be restored."
        case .displayDisconnected: return "The display was disconnected."
        case .windowLost: return "The window closed during the move."
        case .accessibility(let code): return "macOS declined the request (error \(code))."
        case .busy: return "Another move is in progress."
        }
    }

    // MARK: - Misc

    func identifyDisplays() { IdentifyOverlay.show(displays) }

    func requestAccessibility() {
        _ = AccessibilityPermission.isTrusted(prompt: true)
        SystemSettingsLinks.openAccessibility()
    }
}
