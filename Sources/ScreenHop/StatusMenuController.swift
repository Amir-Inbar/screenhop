import AppKit
import Combine
import ScreenHopCore
import ScreenHopMac

/// The menu bar icon and its menu. The menu is rebuilt each time it opens, so
/// it always reflects the current displays and shortcuts.
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let model: AppModel
    private let openSettings: (SettingsPage) -> Void
    private var cancellable: AnyCancellable?

    init(model: AppModel, openSettings: @escaping (SettingsPage) -> Void) {
        self.model = model
        self.openSettings = openSettings
        super.init()
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: "ScreenHop")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "ScreenHop"
        }
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        cancellable = model.$settings.map(\.isEnabled).removeDuplicates().sink { [weak self] enabled in
            self?.statusItem.button?.appearsDisabled = !enabled
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        model.refreshSystemState()
        model.refreshDisplays()
        let enabled = model.settings.isEnabled

        if !model.accessibilityTrusted {
            let item = add(menu, "Allow Accessibility Access…", #selector(grantAccess))
            item.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)
            menu.addItem(.separator())
        }

        let header = NSMenuItem(title: "Move Focused Window To", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        for nd in model.displays {
            let item = add(menu, "Display \(nd.number) — \(nd.display.name)", #selector(moveToDisplay(_:)))
            item.tag = nd.number
            item.image = NSImage(systemSymbolName: nd.display.isBuiltin ? "laptopcomputer" : "display", accessibilityDescription: nil)
            item.isEnabled = enabled
            applyKeyEquivalent(item, model.settings.shortcut(for: .display(nd.number)))
        }
        if model.displays.count > 1 {
            let next = add(menu, "Next Display", #selector(moveNext))
            next.image = NSImage(systemSymbolName: "arrow.right.circle", accessibilityDescription: nil)
            next.isEnabled = enabled
            applyKeyEquivalent(next, model.settings.shortcut(for: .next))
            let prev = add(menu, "Previous Display", #selector(movePrevious))
            prev.image = NSImage(systemSymbolName: "arrow.left.circle", accessibilityDescription: nil)
            prev.isEnabled = enabled
            applyKeyEquivalent(prev, model.settings.shortcut(for: .previous))
        }

        menu.addItem(.separator())
        let toggle = add(menu, "Enable Shortcuts", #selector(toggleEnabled))
        toggle.state = enabled ? .on : .off

        menu.addItem(.separator())
        add(menu, "Settings…", #selector(showSettings), key: ",")
        add(menu, "About ScreenHop", #selector(showAbout))
        menu.addItem(.separator())
        add(menu, "Quit ScreenHop", #selector(quit), key: "q")
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    /// Shows the global shortcut next to the item (display only).
    private func applyKeyEquivalent(_ item: NSMenuItem, _ shortcut: Shortcut?) {
        guard let shortcut, let key = Self.keyEquivalent(for: shortcut.keyCode) else { return }
        item.keyEquivalent = key
        var mask: NSEvent.ModifierFlags = []
        if shortcut.modifiers.contains(.control) { mask.insert(.control) }
        if shortcut.modifiers.contains(.option) { mask.insert(.option) }
        if shortcut.modifiers.contains(.shift) { mask.insert(.shift) }
        if shortcut.modifiers.contains(.command) { mask.insert(.command) }
        item.keyEquivalentModifierMask = mask
    }

    static func keyEquivalent(for keyCode: UInt16) -> String? {
        let arrows: [UInt16: Int] = [123: NSLeftArrowFunctionKey, 124: NSRightArrowFunctionKey,
                                     125: NSDownArrowFunctionKey, 126: NSUpArrowFunctionKey]
        if let a = arrows[keyCode], let scalar = UnicodeScalar(a) { return String(Character(scalar)) }
        if KeyNames.isSpecial(keyCode) { return nil }
        let name = KeyboardLayout.keyName(keyCode)
        return name.count == 1 ? name.lowercased() : nil
    }

    // MARK: Actions

    @objc private func moveToDisplay(_ sender: NSMenuItem) { model.perform(.display(sender.tag)) }
    @objc private func moveNext() { model.perform(.next) }
    @objc private func movePrevious() { model.perform(.previous) }
    @objc private func toggleEnabled() { model.setEnabled(!model.settings.isEnabled) }
    @objc private func grantAccess() { model.requestAccessibility(); openSettings(.general) }
    @objc private func showSettings() { openSettings(model.page == .about ? .displays : model.page) }
    @objc private func showAbout() { openSettings(.about) }
    @objc private func quit() { NSApp.terminate(nil) }
}
