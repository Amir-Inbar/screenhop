import Carbon.HIToolbox
import Foundation
import ScreenHopCore

/// Global hotkeys via Carbon `RegisterEventHotKey`: a public API that needs no
/// Input Monitoring permission and never sees other keystrokes.
public final class HotKeyCenter {
    public typealias Handler = (ShortcutAction) -> Void

    private static let signature: OSType = 0x5348_6F70 // 'SHop'
    private var registered: [UInt32: (ref: EventHotKeyRef, action: ShortcutAction)] = [:]
    private var handlerRef: EventHandlerRef?
    private let handler: Handler
    private var nextID: UInt32 = 1

    public init(handler: @escaping Handler) {
        self.handler = handler
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var hkID = EventHotKeyID()
            let err = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                        nil, MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            guard err == noErr, hkID.signature == HotKeyCenter.signature else { return OSStatus(eventNotHandledErr) }
            Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue().fire(hkID.id)
            return noErr
        }, 1, &spec, me, &handlerRef)
    }

    deinit {
        unregisterAll()
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }

    /// Replaces all registrations. Returns the actions whose shortcut could
    /// not be registered (typically: another app already owns it).
    @discardableResult
    public func register(_ bindings: [(ShortcutAction, Shortcut)]) -> [ShortcutAction] {
        unregisterAll()
        var failed: [ShortcutAction] = []
        for (action, shortcut) in bindings {
            let id = nextID
            nextID &+= 1
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(UInt32(shortcut.keyCode), shortcut.modifiers.carbonFlags,
                                             EventHotKeyID(signature: Self.signature, id: id),
                                             GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref)
            if status == noErr, let ref {
                registered[id] = (ref, action)
            } else {
                failed.append(action)
            }
        }
        return failed
    }

    public func unregisterAll() {
        for (_, entry) in registered { UnregisterEventHotKey(entry.ref) }
        registered.removeAll()
    }

    private func fire(_ id: UInt32) {
        guard let action = registered[id]?.action else { return }
        handler(action)
    }
}

/// Key names for the user's keyboard layout. Uses the current ASCII-capable
/// layout (so a Hebrew or Russian input source still shows Latin letters,
/// matching what macOS menus show).
public enum KeyboardLayout {
    public static func displayString(_ s: Shortcut) -> String {
        s.modifiers.symbols + keyName(s.keyCode)
    }

    public static func keyName(_ keyCode: UInt16) -> String {
        if KeyNames.isSpecial(keyCode) { return KeyNames.name(for: keyCode) }
        if (65...92).contains(keyCode) { return KeyNames.name(for: keyCode) } // keypad
        return character(for: keyCode)?.uppercased() ?? KeyNames.name(for: keyCode)
    }

    static func character(for keyCode: UInt16) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let ptr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { raw -> OSStatus in
            guard let layout = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return -1 }
            return UCKeyTranslate(layout, keyCode, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                  OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, chars.count, &length, &chars)
        }
        guard status == noErr, length > 0 else { return nil }
        let s = String(utf16CodeUnits: chars, count: length).trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }
}

/// Reads macOS keyboard shortcuts (System Settings > Keyboard > Keyboard
/// Shortcuts). Read-only: ScreenHop never modifies system shortcuts.
public enum SystemShortcutReader {
    public static func current() -> [SystemShortcut] {
        let value = CFPreferencesCopyAppValue("AppleSymbolicHotKeys" as CFString,
                                              "com.apple.symbolichotkeys" as CFString)
        return SymbolicHotKeys.shortcuts(from: value as? [String: Any] ?? [:])
    }
}
