import AppKit
import ScreenHopCore
import ScreenHopMac
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
                .frame(width: 214)
                .background(VisualEffectBackground(material: .sidebar).ignoresSafeArea())
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(width: 0.5)
                .ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PageHeader(page: model.page)
                    if !model.accessibilityTrusted && model.page != .about {
                        PermissionBanner()
                    }
                    if let warning = model.storageWarning {
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.orange)
                    }
                    switch model.page {
                    case .displays: DisplaysPage()
                    case .shortcuts: ShortcutsPage()
                    case .general: GeneralPage()
                    case .about: AboutPage()
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 820, minHeight: 560)
        .ignoresSafeArea(.container, edges: .top)
    }
}

// MARK: - Sidebar

extension SettingsPage {
    var title: String {
        switch self {
        case .displays: return "Displays"
        case .shortcuts: return "Shortcuts"
        case .general: return "General"
        case .about: return "About"
        }
    }

    var subtitle: String {
        switch self {
        case .displays: return "Your monitors, their numbers, and the shortcut that sends a window to each."
        case .shortcuts: return "Press a shortcut anywhere to move the focused window — even in Full Screen."
        case .general: return "Startup, feedback, permissions, and defaults."
        case .about: return ""
        }
    }

    var symbol: String {
        switch self {
        case .displays: return "display.2"
        case .shortcuts: return "keyboard"
        case .general: return "gearshape.fill"
        case .about: return "info"
        }
    }

    var color: Color {
        switch self {
        case .displays: return .blue
        case .shortcuts: return .indigo
        case .general: return .gray
        case .about: return .teal
        }
    }
}

private struct Sidebar: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                AppIconView(size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("ScreenHop").font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 4) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 6, height: 6)
                        Text(statusText).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 48) // clears the traffic lights
            .padding(.bottom, 16)

            ForEach(SettingsPage.allCases) { page in
                SidebarItem(page: page, selected: model.page == page) {
                    model.endRecording()
                    model.page = page
                }
            }
            Spacer()
        }
        .padding(.horizontal, 10)
    }

    private var statusText: String {
        if !model.accessibilityTrusted { return "Needs permission" }
        return model.settings.isEnabled ? "Active" : "Paused"
    }

    private var statusColor: Color {
        if !model.accessibilityTrusted { return .orange }
        return model.settings.isEnabled ? .green : .secondary
    }
}

private struct SidebarItem: View {
    let page: SettingsPage
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                IconTile(symbol: page.symbol, color: page.color, size: 22)
                Text(page.title)
                    .font(.system(size: 13))
                    .foregroundStyle(selected ? Color.white : Color.primary)
                Spacer()
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? Color.accentColor : (hovering ? Color.primary.opacity(0.06) : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct PageHeader: View {
    let page: SettingsPage

    var body: some View {
        if page != .about {
            VStack(alignment: .leading, spacing: 4) {
                Text(page.title).font(.system(size: 22, weight: .bold))
                Text(page.subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .padding(.top, 18)
        }
    }
}

// MARK: - Displays

private struct DisplaysPage: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Card {
                ArrangementView()
                    .frame(height: 230)
                    .padding(14)
                Divider()
                HStack {
                    Button {
                        model.identifyDisplays()
                    } label: {
                        Label("Identify Displays", systemImage: "number.square")
                    }
                    Spacer()
                    Text("Arrangement follows System Settings › Displays.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            if let nd = model.selectedDisplay {
                SelectedDisplayCard(nd: nd)
            }

            if !model.rememberedDisplays.isEmpty {
                SectionLabel(text: "Remembered Displays")
                Card {
                    ForEach(Array(model.rememberedDisplays.enumerated()), id: \.element.uuid) { index, item in
                        if index > 0 { RowDivider(inset: 52) }
                        Row(icon: "display", iconColor: .gray, title: item.name,
                            subtitle: "Display \(item.number) · not connected") {
                            Button("Forget") { model.forgetDisplay(item.uuid) }
                        }
                    }
                }
                FootnoteText(text: "ScreenHop keeps each monitor's number so it returns to the same number when you reconnect it.")
            }
        }
    }
}

private struct ArrangementView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        GeometryReader { geo in
            let layout = Self.layout(model.displays.map(\.display.bounds), in: geo.size)
            ZStack(alignment: .topLeading) {
                ForEach(Array(model.displays.enumerated()), id: \.element.display.uuid) { index, nd in
                    let rect = layout[index]
                    MonitorTile(nd: nd,
                                selected: nd.display.uuid == model.selectedDisplayUUID,
                                shortcut: model.settings.shortcut(for: .display(nd.number)).map(model.displayString),
                                size: rect.size)
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                        .onTapGesture { model.selectedDisplayUUID = nd.display.uuid }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: model.displays.map(\.number))
        }
    }

    /// Scales the real display arrangement (global top-left coordinates) to fit.
    static func layout(_ bounds: [CGRect], in size: CGSize) -> [CGRect] {
        guard let first = bounds.first else { return [] }
        let union = bounds.dropFirst().reduce(first) { $0.union($1) }
        let pad: CGFloat = 12
        let scale = min((size.width - 2 * pad) / max(union.width, 1), (size.height - 2 * pad) / max(union.height, 1), 0.2)
        let w = union.width * scale, h = union.height * scale
        let ox = (size.width - w) / 2, oy = (size.height - h) / 2
        return bounds.map { b in
            CGRect(x: ox + (b.minX - union.minX) * scale, y: oy + (b.minY - union.minY) * scale,
                   width: b.width * scale, height: b.height * scale).insetBy(dx: 3, dy: 3)
        }
    }
}

private struct MonitorTile: View {
    let nd: NumberedDisplay
    let selected: Bool
    let shortcut: String?
    let size: CGSize

    var body: some View {
        let compact = size.width < 150 || size.height < 100
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.22, green: 0.47, blue: 0.98), Color(red: 0.50, green: 0.32, blue: 0.92)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .saturation(selected ? 1 : 0.55)
            VStack(spacing: 0) {
                Rectangle().fill(.white.opacity(0.28)).frame(height: max(3, size.height * 0.035))
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(spacing: compact ? 2 : 5) {
                Text("\(nd.number)")
                    .font(.system(size: compact ? 22 : 34, weight: .bold, design: .rounded))
                Text(nd.display.name)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if !compact {
                    Text(verbatim: "\(nd.display.pixelWidth) × \(nd.display.pixelHeight)")
                        .font(.system(size: 10))
                        .opacity(0.85)
                    Text(shortcut ?? "No shortcut")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.black.opacity(0.22)))
                        .padding(.top, 2)
                }
            }
            .foregroundStyle(.white)
            .padding(6)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(.black.opacity(0.25), lineWidth: 0.5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.accentColor, lineWidth: 3)
                .padding(-4)
                .opacity(selected ? 1 : 0)
        )
        .shadow(color: .black.opacity(0.2), radius: 5, y: 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Display \(nd.number), \(nd.display.name)")
        .accessibilityAddTraits(.isButton)
    }
}

private struct SelectedDisplayCard: View {
    @EnvironmentObject var model: AppModel
    let nd: NumberedDisplay

    var body: some View {
        let d = nd.display
        let action = ShortcutAction.display(nd.number)
        Card {
            Row(icon: d.isBuiltin ? "laptopcomputer" : "display", iconColor: .blue, title: d.name,
                subtitle: d.isBuiltin ? "Built-in display" : "External display") {
                Text(d.isBuiltin ? "Built-in" : "External")
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.primary.opacity(0.07)))
            }
            RowDivider()
            Row(title: "Resolution", subtitle: "Looks like \(Int(d.bounds.width)) × \(Int(d.bounds.height))") {
                Text(verbatim: "\(d.pixelWidth) × \(d.pixelHeight) pixels").foregroundStyle(.secondary).font(.system(size: 12))
            }
            RowDivider()
            Row(title: "Display Number",
                subtitle: "Choosing a number used by another connected display swaps the two.") {
                Picker("Display Number", selection: Binding(
                    get: { nd.number },
                    set: { model.setDisplayNumber($0, for: d.uuid) }
                )) {
                    ForEach(1...AppSettings.maxDisplayNumber, id: \.self) { n in
                        Text("Display \(n)").tag(n)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 130)
            }
            RowDivider()
            VStack(alignment: .leading, spacing: 4) {
                Row(title: "Shortcut", subtitle: "Moves the focused window to this display.") {
                    ShortcutRecorder(action: action)
                }
                if let issue = model.issue(for: action) {
                    ShortcutIssueLabel(issue: issue).padding(.leading, 14).padding(.bottom, 10)
                }
            }
            RowDivider()
            Row(title: "Identifier", subtitle: "Stable across reconnects; used to remember this display's number.") {
                Text(d.uuid)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 230, alignment: .trailing)
            }
        }
    }
}

// MARK: - Shortcuts

private struct ShortcutsPage: View {
    @EnvironmentObject var model: AppModel
    @State private var confirmReset = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SectionLabel(text: "Move to a Specific Display")
            Card {
                ForEach(Array(model.shortcutDisplayNumbers.enumerated()), id: \.element) { index, n in
                    if index > 0 { RowDivider(inset: 52) }
                    ShortcutRow(action: .display(n), badge: "\(n)", title: "Display \(n)",
                                subtitle: model.connectedDisplay(number: n)?.display.name ?? "Not connected")
                }
            }

            SectionLabel(text: "Cycle Through Displays")
            Card {
                ShortcutRow(action: .next, symbol: "arrow.right", title: "Next Display",
                            subtitle: "Moves to the next display number, wrapping around.")
                RowDivider(inset: 52)
                ShortcutRow(action: .previous, symbol: "arrow.left", title: "Previous Display",
                            subtitle: "Moves to the previous display number, wrapping around.")
            }

            HStack(alignment: .top) {
                FootnoteText(text: "Click a shortcut to record a new one. Esc cancels, Delete removes it. ScreenHop checks for duplicates and for the shortcuts macOS uses. Shortcuts used by other apps can't always be detected — if one doesn't respond, choose another.")
                Spacer(minLength: 16)
                Button("Reset to Defaults…") { confirmReset = true }
            }
        }
        .confirmationDialog("Reset all shortcuts to their defaults?", isPresented: $confirmReset) {
            Button("Reset Shortcuts", role: .destructive) { model.resetShortcuts() }
        } message: {
            Text("Display 1–3 get ⌃⌥1, ⌃⌥2 and ⌃⌥3 (skipping any macOS already uses). Next and Previous are cleared.")
        }
    }
}

private struct ShortcutRow: View {
    @EnvironmentObject var model: AppModel
    let action: ShortcutAction
    var badge: String?
    var symbol: String?
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.indigo.gradient)
                        .frame(width: 26, height: 26)
                    if let badge {
                        Text(badge).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    } else if let symbol {
                        Image(systemName: symbol).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13))
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                ShortcutRecorder(action: action)
            }
            if let issue = model.issue(for: action) {
                ShortcutIssueLabel(issue: issue).padding(.leading, 38).padding(.top, 6)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - General

private struct GeneralPage: View {
    @EnvironmentObject var model: AppModel
    @State private var confirmRestore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Card {
                Row(icon: "power", iconColor: .green, title: "Enable ScreenHop",
                    subtitle: "Turn off to pause all shortcuts without quitting.") {
                    Toggle("Enable ScreenHop", isOn: Binding(get: { model.settings.isEnabled }, set: { model.setEnabled($0) }))
                        .labelsHidden().toggleStyle(.switch)
                }
                RowDivider(inset: 52)
                Row(icon: "sunrise.fill", iconColor: .orange, title: "Launch at Login", subtitle: launchSubtitle) {
                    HStack {
                        if model.launchAtLogin == .requiresApproval {
                            Button("Open Login Items…") { LaunchAtLogin.openSystemSettings() }
                        }
                        Toggle("Launch at Login", isOn: Binding(
                            get: { model.launchAtLogin == .enabled || model.launchAtLogin == .requiresApproval },
                            set: { model.setLaunchAtLogin($0) }
                        ))
                        .labelsHidden().toggleStyle(.switch)
                        .disabled(model.launchAtLogin == .unavailable)
                    }
                }
                RowDivider(inset: 52)
                Row(icon: "rectangle.inset.filled.and.person.filled", iconColor: .blue, title: "Show Move Feedback",
                    subtitle: "Briefly shows the destination display after a move. Problems are always shown.") {
                    Toggle("Show Move Feedback", isOn: Binding(get: { model.settings.showMoveFeedback }, set: { model.setShowFeedback($0) }))
                        .labelsHidden().toggleStyle(.switch)
                }
            }

            SectionLabel(text: "Permissions")
            Card {
                Row(icon: "hand.raised.fill", iconColor: model.accessibilityTrusted ? .green : .orange,
                    title: "Accessibility",
                    subtitle: model.accessibilityTrusted ? "Allowed. ScreenHop can move windows."
                                                         : "Required to read and move windows.") {
                    HStack(spacing: 8) {
                        Label(model.accessibilityTrusted ? "Allowed" : "Not allowed",
                              systemImage: model.accessibilityTrusted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(model.accessibilityTrusted ? Color.green : Color.orange)
                        Button("Open Privacy Settings…") { model.requestAccessibility() }
                    }
                }
            }
            FootnoteText(text: "ScreenHop works entirely on your Mac. It has no network access, analytics, or accounts, and never reads what's inside your windows.")

            SectionLabel(text: "Maintenance")
            Card {
                if let url = model.settingsFileURL {
                    Row(title: "Settings File", subtitle: (url.path as NSString).abbreviatingWithTildeInPath) {
                        Button("Show in Finder") {
                            if FileManager.default.fileExists(atPath: url.path) {
                                NSWorkspace.shared.activateFileViewerSelecting([url])
                            } else {
                                NSWorkspace.shared.open(url.deletingLastPathComponent())
                            }
                        }
                    }
                    RowDivider()
                }
                Row(title: "Restore Defaults", subtitle: "Resets shortcuts, display numbers, and options.") {
                    Button("Restore Defaults…") { confirmRestore = true }
                }
                RowDivider()
                Row(title: "Version") {
                    Text(model.version).foregroundStyle(.secondary).font(.system(size: 12)).textSelection(.enabled)
                }
            }
        }
        .confirmationDialog("Restore all ScreenHop settings to their defaults?", isPresented: $confirmRestore) {
            Button("Restore Defaults", role: .destructive) { model.restoreAllDefaults() }
        } message: {
            Text("Shortcuts, display numbers, and options are reset, and Launch at Login is turned off. macOS shortcuts and other apps are not affected.")
        }
    }

    private var launchSubtitle: String {
        if let error = model.launchAtLoginError { return "Couldn't change: \(error)" }
        switch model.launchAtLogin {
        case .enabled: return "ScreenHop starts when you log in."
        case .disabled: return "Start ScreenHop automatically when you log in."
        case .requiresApproval: return "Waiting for approval in System Settings › General › Login Items."
        case .unavailable: return "Available when ScreenHop runs as an app bundle."
        }
    }
}

// MARK: - About

private struct AboutPage: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 10) {
                AppIconView(size: 108)
                Text("ScreenHop").font(.system(size: 26, weight: .bold))
                Text("One shortcut. Any screen.").font(.system(size: 14)).foregroundStyle(.secondary)
                Text("Version \(model.version)").font(.system(size: 11)).foregroundStyle(.tertiary).textSelection(.enabled)
            }
            .padding(.top, 36)
            .frame(maxWidth: .infinity)

            Card {
                Row(icon: "checkmark.seal.fill", iconColor: .green, title: "Free and Open Source",
                    subtitle: "Released under the MIT License.") {
                    Button("View License") { openLicense() }
                }
                RowDivider(inset: 52)
                Row(icon: "lock.fill", iconColor: .blue, title: "Private by Design",
                    subtitle: "No network access, analytics, accounts, or crash uploads.") { EmptyView() }
            }
            .frame(maxWidth: 520)

            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: "Acknowledgments")
                Card {
                    Row(title: "Apple Accessibility & CoreGraphics",
                        subtitle: "ScreenHop uses only public macOS APIs: AXFullScreen, AXPosition, and display UUIDs.") { EmptyView() }
                    RowDivider()
                    Row(title: "Hammerspoon",
                        subtitle: "An early prototype used Hammerspoon (MIT). ScreenHop is an independent Swift app and contains no Hammerspoon code.") { EmptyView() }
                }
            }
            .frame(maxWidth: 520)
        }
        .frame(maxWidth: .infinity)
    }

    private func openLicense() {
        if let url = Bundle.main.url(forResource: "LICENSE", withExtension: "txt") {
            NSWorkspace.shared.open(url)
        }
    }
}
