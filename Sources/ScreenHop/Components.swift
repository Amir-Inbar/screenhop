import AppKit
import ScreenHopCore
import ScreenHopMac
import SwiftUI

// MARK: - Layout primitives

/// A grouped settings card, like System Settings' inset groups.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 0.5)
            )
    }
}

/// One row in a card: optional icon, title + subtitle, trailing accessory.
struct Row<Accessory: View>: View {
    var icon: String?
    var iconColor: Color = .accentColor
    var title: String
    var subtitle: String?
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            if let icon {
                IconTile(symbol: icon, color: iconColor, size: 26)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            accessory
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 44)
    }
}

struct RowDivider: View {
    var inset: CGFloat = 14
    var body: some View { Divider().padding(.leading, inset) }
}

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.primary)
            .padding(.leading, 4)
            .padding(.top, 4)
    }
}

struct FootnoteText: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }
}

/// White SF Symbol on a colored rounded square (System Settings style).
struct IconTile: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(LinearGradient(colors: [color.opacity(0.85), color], startPoint: .top, endPoint: .bottom))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: size * 0.52, weight: .semibold))
                    .foregroundStyle(.white)
            )
    }
}

// MARK: - Keycaps & shortcut recorder

/// Renders a shortcut as individual keycaps: ⌃ ⌥ 2
struct KeyCaps: View {
    let shortcut: Shortcut
    let keyName: String

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .frame(minWidth: 18, minHeight: 18)
                    .padding(.horizontal, part.count > 1 ? 5 : 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Color(nsColor: .windowBackgroundColor))
                            .shadow(color: .black.opacity(0.18), radius: 0, x: 0, y: 1)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5)
                    )
            }
        }
    }

    private var parts: [String] {
        shortcut.modifiers.symbols.map(String.init) + [keyName]
    }
}

struct ShortcutRecorder: View {
    @EnvironmentObject var model: AppModel
    let action: ShortcutAction
    @State private var pulse = false

    private var isRecording: Bool { model.recordingAction == action }
    private var shortcut: Shortcut? { model.settings.shortcut(for: action) }

    var body: some View {
        HStack(spacing: 6) {
            Button {
                isRecording ? model.endRecording() : model.beginRecording(action)
            } label: {
                HStack(spacing: 6) {
                    if isRecording {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 7, height: 7)
                            .opacity(pulse ? 0.35 : 1)
                            .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: pulse)
                            .onAppear { pulse = true }
                            .onDisappear { pulse = false }
                        Text(model.liveModifiers.isEmpty ? "Type Shortcut" : model.liveModifiers.symbols + "…")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                    } else if let shortcut {
                        KeyCaps(shortcut: shortcut, keyName: KeyboardLayout.keyName(shortcut.keyCode))
                    } else {
                        Text("Record Shortcut")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(minWidth: 132, minHeight: 26)
                .padding(.horizontal, 8)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isRecording ? Color.accentColor.opacity(0.12) : Color(nsColor: .textBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(isRecording ? Color.accentColor : Color(nsColor: .separatorColor),
                                      lineWidth: isRecording ? 1.5 : 0.5)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isRecording ? "Press a shortcut. Esc cancels, Delete removes."
                              : shortcut == nil ? "Click to record a shortcut" : "Click to change this shortcut")
            .accessibilityLabel(shortcut.map { "Shortcut \(model.displayString($0))" } ?? "No shortcut")

            Button {
                model.clearShortcut(action)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .help("Remove shortcut")
            .opacity(shortcut != nil && !isRecording ? 1 : 0)
            .disabled(shortcut == nil || isRecording)
            .accessibilityLabel("Remove shortcut")
        }
    }
}

/// Inline validation message under a shortcut row.
struct ShortcutIssueLabel: View {
    let issue: ShortcutIssue

    var body: some View {
        Label {
            Text(issue.message).font(.system(size: 11))
        } icon: {
            Image(systemName: issue.isBlocking ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(issue.isBlocking ? Color.red : Color.orange)
                .font(.system(size: 10))
        }
        .foregroundStyle(.secondary)
    }
}

// MARK: - Permission banner

struct PermissionBanner: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(symbol: "hand.raised.fill", color: .orange, size: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text("Allow ScreenHop to move windows")
                    .font(.system(size: 13, weight: .semibold))
                Text("macOS requires Accessibility access so ScreenHop can read and change window positions. ScreenHop never reads window contents. Turn on ScreenHop in Privacy & Security › Accessibility. After an update, if ScreenHop is already listed, select it, remove it with –, then add it again.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button("Open Settings…") { model.requestAccessibility() }
                .controlSize(.regular)
                .keyboardShortcut(.defaultAction)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.orange.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.35), lineWidth: 0.5)
        )
    }
}

// MARK: - App icon (drawn, no image assets)

struct AppIconView: View {
    var size: CGFloat = 96

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.24, green: 0.52, blue: 1.0), Color(red: 0.42, green: 0.27, blue: 0.93)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
            HStack(spacing: size * 0.06) {
                screen(size * 0.30, filled: false)
                Image(systemName: "arrow.right")
                    .font(.system(size: size * 0.14, weight: .heavy))
                    .foregroundStyle(.white.opacity(0.9))
                screen(size * 0.30, filled: true)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.22), radius: size * 0.06, y: size * 0.03)
    }

    private func screen(_ w: CGFloat, filled: Bool) -> some View {
        RoundedRectangle(cornerRadius: w * 0.12, style: .continuous)
            .fill(filled ? Color.white : Color.white.opacity(0.0))
            .overlay(RoundedRectangle(cornerRadius: w * 0.12, style: .continuous)
                .strokeBorder(.white, lineWidth: max(1.5, w * 0.08)))
            .frame(width: w, height: w * 0.68)
    }
}

/// Sidebar-style translucent background.
struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .followsWindowActiveState
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
