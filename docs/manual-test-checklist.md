# Manual desktop verification

Automated tests cover the pure logic with fakes. These checks need a real
desktop and are recorded here by a human. **Unchecked = not yet verified.**

## Setup (Phase 2 proof of concept)

```sh
scripts/dev.sh build
scripts/dev.sh poc check-permission   # grant Accessibility to your terminal app
scripts/dev.sh poc list-displays
```

To move a window, run the command and click the target window within 3 seconds:

```sh
scripts/dev.sh poc inspect
scripts/dev.sh poc move --to 2
scripts/dev.sh poc move --to 1
scripts/dev.sh poc move --to next
```

Each `move` prints a timestamped step log and the result. Paste it into the
results column.

## Checklist

| # | Scenario | Expected | Result |
|---|---|---|---|
| 1 | `list-displays`, built-in only | Display 1 = built-in, UUID shown | ✅ 2026-11-13: ran on this Mac, built-in detected with UUID |
| 2 | `list-displays` with external monitor | Built-in = 1, external = 2 | ☐ |
| 3 | Chrome, native Full Screen, built-in → 2 | Exits FS, moves, re-enters FS on 2; built-in returns to previous desktop | ☐ |
| 4 | Chrome, Full Screen, 2 → 1 | Same in reverse | ☐ |
| 5 | IntelliJ, Full Screen, 1 → 2 → 1 | Same | ☐ |
| 6 | Finder normal window 1 → 2 | Keeps size, stays fully visible | ☐ |
| 7 | Maximized ("Fill") window | Fills target's visible area | ☐ |
| 8 | macOS-tiled left half | Lands on left half of target | ☐ |
| 9 | `move --to 1` while already on 1 | `alreadyOnTarget`, nothing changes | ☐ |
| 10 | `move --to 5` (no such display) | `targetDisplayNotFound`, nothing changes | ☐ |
| 11 | Unplug the target monitor mid-move | Failure reported, window back in Full Screen on source | ☐ |
| 12 | App that blocks AX Full Screen toggling | `unsupportedWindow`, window untouched | ☐ |
| 13 | Three monitors, `next` / `prev` | Cycles 1→2→3→1 | ☐ |
| 14 | Rapid presses of ⌃⌥2 | Extra presses ignored during a move | ☐ |
| 14a | ⌃⌥1/⌃⌥2 global shortcuts from Chrome Full Screen | Moves and restores Full Screen; HUD on target | ☐ |
| 14b | Record a new shortcut in Settings | Keycaps update; works immediately; survives app restart | ☐ |
| 14c | Record a duplicate (e.g. ⌃⌥1 for Display 2) | Red message, beep, not saved | ☐ |
| 14d | Record a macOS shortcut that reaches the app (e.g. ⌘⇧3 if enabled) | "Used by macOS" message, not saved | ☐ |
| 14e | Delete / × button removes a shortcut; Reset to Defaults restores ⌃⌥1–3 | As described | ☐ |
| 14f | Change a display's number in Displays | Numbers swap; menu and Shortcuts page update | ☐ |
| 14g | Enable toggle (Settings and menu) | Shortcuts stop and resume; menu icon dims | ☐ |
| 14h | Launch at Login toggle | Appears in System Settings › Login Items | ☐ |
| 14i | Identify Displays | Large number on each display for ~2 s | ☐ |
| 14j | Menu bar menu: Move To items, Settings…, About, Quit | All work | ☐ |
| 14k | Light and dark appearance | Readable, native look | ☐ |
| 15 | Monitor disconnect/reconnect keeps numbers (Phase 3) | Same number after reconnect | ☐ |
| 16 | Existing Hammerspoon installed (Phase 5) | Both work, no shared prefs/permissions | ☐ |
| 17 | Clean-user install from DMG (Phase 5) | Open Anyway flow, permission prompt, works | ☐ |
| 18 | Uninstall and reinstall (Phase 5) | Only ScreenHop files removed | ☐ |
| 19 | Release DMG built by `scripts/package.sh` | Universal binary, ad-hoc + hardened runtime, mounted DMG verified | ✅ 2026-11-14: `lipo` x86_64+arm64, `codesign --verify --strict` ok, read-only mount check ok |
| 20 | Gatekeeper assessment of release app | Rejected until approved (not notarized) | ✅ 2026-11-14: `spctl` "rejected"; `syspolicy_check`: ad-hoc signed, no notarization ticket (documented) |
| 21 | Downloaded DMG, quarantined, on macOS 15+ | "Not Opened" → Privacy & Security → Open Anyway works | ☐ |
| 22 | Update over an older version | Settings kept; Accessibility must be re-granted (banner explains) | ☐ |
| 23 | Settings window, both appearances (renders) | Readable, no clipped text | ✅ 2026-11-14: all four pages rendered in light and dark from the app's views |
