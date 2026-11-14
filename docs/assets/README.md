# Documentation media

## Where each image comes from

| File | Source |
|---|---|
| `app-icon.png` | The app icon, rendered from `AppIconView` (the same artwork as `Resources/AppIcon.icns`). |
| `settings-displays.png`, `settings-displays-dark.png`, `settings-shortcuts.png`, `settings-general.png` | The real settings window, rendered by the app's own SwiftUI views with `scripts/dev.sh render NAME` on a Mac with one built-in display. They are not mockups. `settings-general.png` is cropped above the Maintenance section, which shows a development-only path. |

Because these renders are made off-screen, two things differ slightly from the
live window: the sidebar has no translucency, and switches use the gray
"window not focused" color that macOS also uses when another app is active.

## Pending real captures

These need a real desktop (Screen Recording permission and, for the demo,
two displays) and will be added after they are recorded on real hardware:

| File | What to capture |
|---|---|
| `screenhop-demo.gif` | 8–15 s: Chrome in native Full Screen on the built-in display → press ⌃⌥2 (keystroke overlay) → Chrome moves to Display 2 and returns to Full Screen → press ⌃⌥1 → back. Use a clean browser profile with a neutral page; hide notifications (Focus mode). |
| `menu-bar.png` | The ScreenHop menu open from the menu bar. |
| `identify-displays.png` | The Identify Displays overlay on two displays. |
| `installation.png` | The opened DMG window (ScreenHop + Applications). |

Recording workflow (no third-party tools needed):

1. Turn on a Focus mode, close private windows, use a plain desktop picture.
2. Press ⇧⌘5, choose **Record Selected Portion**, record the demo, stop from the menu bar.
3. Convert the `.mov` to a GIF with any local tool (for example `ffmpeg` with
   a generated palette, 12 fps, 960 px wide), aiming for under 5 MB.
4. Save as `docs/assets/screenhop-demo.gif` and reference it at the top of the
   README (a marker comment shows where).
