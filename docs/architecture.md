# Architecture

## Technology decision (Phase 1)

ScreenHop is a native Swift app built with SwiftPM using only the free Command
Line Tools. We evaluated Lua + Hammerspoon and Python + PyObjC first:

| Concern | Bundled Hammerspoon | Python + PyObjC | Native Swift (chosen) |
|---|---|---|---|
| Full Screen move | `hs.window:setFullScreen` wraps the public `AXFullScreen` attribute | Same AX calls via PyObjC | Same AX calls, directly |
| App identity | `org.hammerspoon.Hammerspoon`; renaming breaks the notarized signature (fork + rebuild with full Xcode) | Own ID, but TCC identity can resolve to the Python binary | Own ID, own TCC entry |
| Coexistence with user's Hammerspoon | Shared prefs/TCC unless forked | Independent | Independent |
| Telemetry | Ships Sentry crash upload (opt-out pref) | None by default | None |
| Settings UI | `hs.webview` workaround | PyObjC/AppKit, verbose | SwiftUI |
| Bundle size | ~20 MB + Lua config | ~40–60 MB runtime | a few MB |
| Toolchain | Xcode (for a fork) | py2app + signing every dylib | Command Line Tools only |

The previous Hammerspoon prototype worked because of the public `AXFullScreen`
Accessibility attribute; that attribute is all we need.

## Overview

```mermaid
flowchart LR
    user([Hotkey ⌃⌥N]) --> HK[HotKeyCenter<br/>Carbon RegisterEventHotKey]
    subgraph App["ScreenHop (menu bar app)"]
        AM[AppModel] --> UI[Settings / menu / HUD]
    end
    HK --> AM
    AM --> MC
    subgraph Core["ScreenHopCore (pure, unit-tested)"]
        MC[MoveCoordinator] --> ME[MoveEngine<br/>Full Screen state machine]
        ME --> DR[DisplayResolver + Geometry]
        ME -. protocol .-> WH{{WindowHandle}}
        DR -. protocol .-> DP{{DisplayProvider}}
        ME -. protocol .-> CL{{Clock}}
    end
    subgraph Mac["ScreenHopMac (adapters)"]
        AX[AXWindow<br/>Accessibility API]
        SD[SystemDisplays<br/>CoreGraphics / NSScreen]
    end
    WH --> AX
    DP --> SD
    AX --> W[(Focused window)]
```

Tests replace the three protocols with fakes (`FakeWindow`, `FakeDisplays`,
`FakeClock`). Key decisions are recorded as ADRs in [`docs/adr/`](adr/).

## Modules

```
Sources/
  ScreenHopCore/        pure logic, no AppKit, no AX — unit tested
    Display.swift         Display model (stable UUID), DisplayProvider protocol
    DisplayResolver.swift numbering (built-in = 1, then arrangement), saved assignments, next/prev
    Geometry.swift        display-for-frame, layout classification, frame mapping
    MoveEngine.swift      WindowHandle/Clock protocols, Full Screen state machine, MoveCoordinator
    PathGuard.swift       destination validation for tooling (see security.md)
    Shortcut.swift        Shortcut / KeyModifiers / ShortcutAction, key names
    AppSettings.swift     persisted settings, sanitizing, display-number swaps
    ShortcutValidator.swift  duplicate / modifier / macOS-conflict checks, symbolic hotkey parser
    SettingsStore.swift   atomic JSON persistence; corrupt files kept as backups
  ScreenHopMac/         macOS adapters
    AXWindow.swift        AXUIElement window, focused-window lookup, permission check
    SystemDisplays.swift  CoreGraphics/NSScreen display enumeration
    HotKeyCenter.swift    Carbon RegisterEventHotKey, keyboard-layout key names, system shortcut reader
    SystemIntegration.swift  launch at login (SMAppService), System Settings links
  ScreenHop/            menu bar app (AppKit + SwiftUI)
    AppModel.swift        state, persistence, hotkey registration, recording, background moves
    StatusMenuController  menu bar icon and menu
    SettingsView.swift    settings window: Displays, Shortcuts, General, About
    Components.swift      cards, rows, keycaps, shortcut recorder, permission banner
    Overlays.swift        move-feedback HUD and Identify Displays overlay (non-activating panels)
    DevSnapshots.swift    dev-only PNG rendering of settings pages
  screenhop-poc/        Phase 2 command-line proof of concept
Tests/ScreenHopCoreTests  Swift Testing suites with fake windows/displays/clock
```

## Coordinates

Everything uses the global **top-left-origin** space shared by
`CGDisplayBounds` and `AXPosition`. `NSScreen.visibleFrame` (bottom-left
origin) is converted once in `SystemDisplays`.

## Display identity

- `CGDirectDisplayID` is session-scoped and never persisted.
- `CGDisplayCreateUUIDFromDisplayID` gives a UUID that is stable across
  reconnects for the same monitor. Persistence (Phase 3) keys on it.
- Default numbering: built-in display = 1, then left-to-right, top-to-bottom.
  Saved assignments override defaults, and several monitors may share a saved
  number (e.g. "home" and "office" monitor are both Display 2).
- Mirrored displays: only the primary of each mirror set is listed.

## Full Screen move algorithm

`MoveEngine.move(_:to:)`:

1. Snapshot displays, number them, find the window's display (largest overlap).
2. Resolve the target, then stop if the window is already there.
3. **Normal / maximized / tiled windows:** map the frame (proportionally for
   maximized/tiled, keeping the size for normal windows), set position → size →
   position, and wait until the window settles on the target.
4. **Native Full Screen:**
   1. Require `AXFullScreen` to be settable; otherwise report
      `unsupportedWindow` without touching the window.
   2. Set `AXFullScreen = false`. Wait until it reads false **and** the frame
      is unchanged for 150 ms (timeout 3 s).
   3. Check that the target display is still connected.
   4. Move the windowed frame onto the target and verify it (timeout 1.5 s).
   5. Set `AXFullScreen = true`. Wait until it reads true **and** the window is
      on the target (timeout 4 s). Retry once.
   6. Raise the window and activate its app.
5. **Recovery:** if a step after exiting fails, re-enter Full Screen wherever
   the window is, and report both the failure and the recovery result.

All waits poll real state with bounded timeouts. There are no fixed sleeps.
`MoveCoordinator` drops new requests while a move runs (rapid key presses).
Only the focused standard window (`AXStandardWindow`) of the frontmost app is
ever touched.

## Shortcuts and settings (Phase 3)

- Global hotkeys use Carbon `RegisterEventHotKey` with `kEventHotKeyExclusive`.
  If registration fails, another app owns the shortcut, and the UI says so.
- Before a shortcut is saved, it is checked for: a required modifier (⌃, ⌥ or ⌘,
  or F13–F20 alone), duplicates within ScreenHop, macOS shortcuts read
  **read-only** from `com.apple.symbolichotkeys` plus documented defaults, and
  well-known app shortcuts (⌘Q, ⌘W, ⌃⌘F…). ⌃⌥ shortcuts get a non-blocking
  warning when VoiceOver is on. ScreenHop never changes system shortcuts.
- Defaults: ⌃⌥1–3, skipped if macOS already uses one. Next/Previous start
  unbound (⌃⌥←/→ are VoiceOver and window-manager keys).
- Global hotkeys are paused while recording a shortcut.
- Settings are saved as JSON at `~/Library/Application Support/ScreenHop/settings.json`.
  The dev bundle saves inside the workspace instead, at `.build-local/appdata/`.
- Display numbers are saved per display UUID whenever displays change, so
  monitors keep their numbers across reconnects.
- Moves run on a background queue using a display snapshot taken on the main
  thread. Presses during a move are ignored.

## Permissions

- **Accessibility** is required to read and move other apps' windows.
- Global hotkeys use Carbon `RegisterEventHotKey`, which needs no extra
  permission (unlike event taps / Input Monitoring).

## Packaging (Phase 5)

`scripts/package.sh` builds release binaries for arm64 and x86_64 separately
(`--triple`), merges them with `lipo`, assembles the bundle with
`Resources/AppIcon.icns`, signs it ad-hoc with the hardened runtime, and
creates a UDZO disk image plus a SHA-256 checksum. See
[release.md](release.md).
