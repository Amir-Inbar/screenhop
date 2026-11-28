# Changelog

All notable changes to ScreenHop are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- Architecture Decision Records in `docs/adr/` (native Swift, pure core with
  platform adapters, state-verified Full Screen moves).
- Mermaid architecture diagram and a Design decisions section in the README.
- Secret scanning with gitleaks on every push and pull request, Dependabot
  updates for GitHub Actions, pre-commit hooks and `.editorconfig`.

### Changed
- Build scripts pass shellcheck (no behaviour change).

## [1.0.0-beta.1] - 2026-11-14

First public beta.

### Added
- Move the focused window to a specific display with a global shortcut
  (defaults: ⌃⌥1, ⌃⌥2, ⌃⌥3), or to the next/previous display.
- Native Full Screen windows leave Full Screen, move, and return to Full
  Screen on the target display. Every step is verified; failures are reported
  and the window is put back into Full Screen where it was.
- Normal, maximized and tiled windows are moved and scaled to the target's
  visible area.
- Stable display numbering (built-in = 1, then left to right), changeable in
  Settings and remembered per monitor across reconnects.
- Shortcut recorder with checks for duplicates, macOS system shortcuts,
  common app shortcuts, shortcuts owned by other apps, and VoiceOver.
- Menu bar app with a Settings window (Displays, Shortcuts, General, About),
  Identify Displays, move feedback, Launch at Login, Light and Dark Mode.
- Universal (Apple silicon + Intel) app in a drag-to-install DMG with a
  SHA-256 checksum.

### Known limitations
- Moving between physical monitors has not yet been verified on a real
  multi-monitor setup (see docs/manual-test-checklist.md).
- Not notarized by Apple: the first launch needs **Open Anyway** in
  System Settings → Privacy & Security.
- After updating, Accessibility permission must be granted again.
- Built for macOS 13 or later; tested on macOS 26.

[1.0.0-beta.1]: https://github.com/Amir-Inbar/screenhop/releases/tag/v1.0.0-beta.1
