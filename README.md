<div align="center">

<img src="docs/assets/app-icon.png" width="128" height="128" alt="ScreenHop app icon">

# ScreenHop

**One shortcut. Any screen.**

Move the focused Mac window, even one in native Full Screen, to another monitor with a single keyboard shortcut.

[![Download](https://img.shields.io/github/v/release/Amir-Inbar/screenhop?include_prereleases&label=download&color=4a7cff)](https://github.com/Amir-Inbar/screenhop/releases)
[![macOS 13+](https://img.shields.io/badge/macOS-13%20Ventura%20or%20later-555)](#requirements)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![CI](https://github.com/Amir-Inbar/screenhop/actions/workflows/ci.yml/badge.svg)](https://github.com/Amir-Inbar/screenhop/actions/workflows/ci.yml)

[**Download the latest release**](https://github.com/Amir-Inbar/screenhop/releases) · [Install](#installation) · [How to use](#how-to-use-screenhop) · [Troubleshooting](#troubleshooting)

</div>

---

> [!NOTE]
> **ScreenHop is in public beta.** Every part of the app is built and covered
> by automated tests, but moving windows between *physical* monitors has not yet
> been checked on a real multi-monitor setup. Please
> [report anything that doesn't work](https://github.com/Amir-Inbar/screenhop/issues/new/choose).
> See [what has been verified](docs/manual-test-checklist.md).

## What it does

Chrome is in Full Screen on your MacBook. You press **⌃⌥2** (Control‑Option‑2).
ScreenHop takes Chrome out of Full Screen, moves it to Display 2, and puts it
back in Full Screen there. Press **⌃⌥1** and it comes back.

macOS has no built-in shortcut for this. Full Screen windows can't be dragged
to another display, so you normally have to leave Full Screen, drag the window,
and enter Full Screen again.

<!-- Demo GIF: pending a real recording on a multi-monitor setup (see docs/assets/README.md). -->

## Features

| | |
|---|---|
| **Native Full Screen, kept** | Full Screen windows leave Full Screen, move, and return to Full Screen on the new display. ScreenHop checks each step and reports a problem instead of claiming success. |
| **Go straight to any monitor** | Each monitor has a number. **⌃⌥1**, **⌃⌥2** and **⌃⌥3** send the focused window to that display. You can also set Next and Previous display shortcuts. |
| **Your shortcuts** | Record any shortcut in Settings. ScreenHop blocks duplicates and shortcuts macOS already uses, and warns when another app has taken one. |
| **Displays recognized automatically** | The built-in display is 1, others follow your arrangement left to right. You can renumber them. |
| **Monitors remembered** | Each monitor keeps its number when you unplug it and plug it back in. Monitors are recognized by the ID macOS gives them, not by port. |
| **Works with normal windows too** | Regular, maximized and half-screen tiled windows move as well, scaled to fit the new display. |
| **Menu bar app** | Lives in the menu bar, with no Dock icon. Every action is also in its menu. |
| **Light and Dark Mode** | A native settings window that follows your system appearance. |
| **Private** | Everything runs on your Mac. No network access, analytics, or accounts. |

## Requirements

- macOS 13 Ventura or later. So far tested on macOS 26 on Apple silicon; reports from other versions are welcome.
- Apple silicon or Intel Mac. The app is a universal binary.
- Accessibility permission, which macOS asks you to grant on first launch.
- Two or more displays to actually move windows. With one display, ScreenHop
  tells you the window is already there.

## Installation

### 1. Download

Open the [Releases page](https://github.com/Amir-Inbar/screenhop/releases) and
download **ScreenHop-*version*.dmg** from the newest release.

### 2. Open the disk image and drag ScreenHop to Applications

Double-click the downloaded `.dmg`. In the window that opens, drag
**ScreenHop** onto the **Applications** folder. Then eject the disk image
(click ⏏ next to "ScreenHop" in the Finder sidebar).

<!-- Screenshot pending: installation.png (see docs/assets/README.md). -->

### 3. Open ScreenHop and approve it in macOS

ScreenHop is free and isn't sold through Apple, so it's not notarized by
Apple. That costs a paid developer membership. macOS therefore asks you to
confirm the first time you open it. You only do this once per version.

**macOS 15 Sequoia and later**

1. Open **Applications** and double-click **ScreenHop**. macOS says it can't
   verify the app. Click **Done**. Don't choose *Move to Trash*.
2. Open **System Settings → Privacy & Security** and scroll down to
   **Security**. You'll see *"ScreenHop" was blocked to protect your Mac.*
3. Click **Open Anyway**, confirm with your password or Touch ID, then click
   **Open Anyway** again.

**macOS 13 Ventura and macOS 14 Sonoma**

1. In **Applications**, **Control-click** (or right-click) **ScreenHop** and
   choose **Open**.
2. Click **Open** in the dialog.

> [!IMPORTANT]
> Never turn off Gatekeeper for your whole Mac to install an app. These steps
> approve only ScreenHop. You can check the download first by comparing its
> checksum with the `.sha256` file on the release page:
> `shasum -a 256 ~/Downloads/ScreenHop-*.dmg` (optional, in Terminal).

### 4. Allow Accessibility access

ScreenHop opens its Settings window and shows an orange **Allow ScreenHop to
move windows** banner.

1. Click **Open Settings…**. macOS opens **Privacy & Security → Accessibility**.
2. Turn on **ScreenHop**, and confirm with your password or Touch ID.
3. Go back to ScreenHop. The banner disappears and the sidebar shows
   **Active**. No restart is needed.

### 5. Try it

Click any window, for example Safari, and press **⌃⌥2** to send it to
Display 2. Press **⌃⌥1** to bring it back. Try the same with a Full Screen
window (press **⌃⌘F** to enter Full Screen first).

## How to use ScreenHop

### A. Moving a Full Screen window

1. Click the window so it's the active one. Full Screen or not, it doesn't matter.
2. Press the shortcut for the display you want, for example **⌃⌥2**.
3. A Full Screen window leaves Full Screen, moves, and returns to Full Screen on
   that display. This takes about a second because macOS animates both
   transitions. A small panel on the destination shows **Display 2**.

If the window is already on that display, ScreenHop says so and does nothing.
If something goes wrong, for example the app refuses to leave Full Screen,
ScreenHop shows why and puts the window back into Full Screen where it was.
Pressing the shortcut again while a move is running is ignored.

### B. Choosing which monitor is which number

<img src="docs/assets/settings-displays.png" width="720" alt="ScreenHop Settings, Displays page, showing the monitor arrangement and the selected display's details">

Open **Settings → Displays**. The drawing matches your arrangement in
*System Settings → Displays*. Click a monitor to see:

- its **name** and **resolution**, plus whether it's the built-in display,
- its **Display Number**. Choose another number to renumber it. If a connected
  monitor already has that number, the two swap.
- its **Shortcut**, which you can record right there.

Monitors you've used before but that aren't connected now appear under
**Remembered Displays**, so they keep their number. Click **Forget** to remove
one.

### C. Customizing keyboard shortcuts

<img src="docs/assets/settings-shortcuts.png" width="720" alt="ScreenHop Settings, Shortcuts page, with keycaps for each display">

Open **Settings → Shortcuts**.

1. Click the shortcut field next to an action. It says **Type shortcut**.
2. Press the new combination, for example **⌃⌥⌘2**. It's saved and active
   immediately.
3. Press **Esc** to cancel, or **Delete** to remove the shortcut. You can also
   click the **×** next to a field.

A shortcut needs at least one of ⌃ Control, ⌥ Option or ⌘ Command. F13–F20 can
be used alone. **Reset to Defaults…** restores ⌃⌥1–3.

### D. Identifying monitors

Click **Identify Displays** on the Displays page. A large number appears on
every monitor for two seconds, so you can see which one is "2".

<!-- Screenshot pending: identify-displays.png (see docs/assets/README.md). -->

### E. Menu bar controls

Click the ScreenHop icon (two overlapping rectangles) in the menu bar:

| Menu item | What it does |
|---|---|
| **Display 1, Display 2…** (under the *Move Focused Window To* heading) | Moves the window that was active before you opened the menu. Each item shows its shortcut. |
| **Next Display / Previous Display** | Moves the window one display along, wrapping around. |
| **Enable Shortcuts** | Turns all ScreenHop shortcuts on or off. The icon dims when off. |
| **Settings…** | Opens the Settings window. |
| **About ScreenHop** | Version and license. |
| **Quit ScreenHop** | Quits. Shortcuts stop working until you open it again. |

If Accessibility permission is missing, the menu's first item says so and
opens the right settings page.

<!-- Screenshot pending: menu-bar.png (see docs/assets/README.md). -->

### F. Settings pages

| Page | What's there |
|---|---|
| **Displays** | Monitor arrangement, names, resolutions, numbers, per-display shortcuts, Identify Displays, remembered monitors. |
| **Shortcuts** | All shortcuts in one list: Display 1–N, Next Display, Previous Display. Reset to Defaults. |
| **General** | Enable ScreenHop, Launch at Login, Show Move Feedback, Accessibility status, where settings are stored (Show in Finder), Restore Defaults. |
| **About** | Version, license, privacy statement, acknowledgments. |

<img src="docs/assets/settings-general.png" width="720" alt="ScreenHop Settings, General page">

<details>
<summary>Dark Mode</summary>

<img src="docs/assets/settings-displays-dark.png" width="720" alt="ScreenHop Settings, Displays page in Dark Mode">

</details>

## Default keyboard shortcuts

| Shortcut | Action |
|---|---|
| **⌃⌥1** (Control‑Option‑1) | Move the focused window to Display 1 (the built-in display) |
| **⌃⌥2** (Control‑Option‑2) | Move the focused window to Display 2 |
| **⌃⌥3** (Control‑Option‑3) | Move the focused window to Display 3 |
| *not set* | Next Display, Previous Display. Record them in Settings → Shortcuts. |

Next and Previous have no default because the obvious choices, ⌃⌥← and ⌃⌥→,
are used by VoiceOver and many window managers.

### When a shortcut conflicts

| Situation | What ScreenHop does |
|---|---|
| A default (⌃⌥1–3) is already used by macOS on your Mac | It's left unassigned on first launch. Pick another in Settings. |
| You record a shortcut macOS uses, for example a Mission Control shortcut | Rejected: *Used by macOS for "…"*. Your macOS settings are never changed. |
| You record a shortcut already used for another ScreenHop action | Rejected: *Already used for "…"*. |
| You record a common app shortcut such as ⌘Q, ⌘W or ⌃⌘F | Rejected, so ScreenHop never steals it from your apps. |
| Another app has already reserved the shortcut globally | Saved, with a warning: *Another app is already using this shortcut.* It won't work until you change it or quit the other app. |
| VoiceOver is on and you record a ⌃⌥ shortcut | Saved, with a warning that it can interfere with VoiceOver. |

## Troubleshooting

<details>
<summary><b>ScreenHop doesn't open, or nothing seems to happen</b></summary>

ScreenHop has no Dock icon. Look for its icon in the menu bar at the top
right. If the menu bar is crowded, the icon may be hidden behind the notch.
Open ScreenHop from Applications again to show the Settings window. If you
use a menu bar manager such as Bartender or Ice, check its hidden section.
</details>

<details>
<summary><b>macOS says ScreenHop "can't be opened" or "could not verify" it</b></summary>

This is expected for free apps that aren't notarized. Follow
[step 3 of the installation](#3-open-screenhop-and-approve-it-in-macos). If
there's no **Open Anyway** button in Privacy & Security, try opening ScreenHop
once more, then check again. The button appears for about an hour after the
attempt. If macOS says the app is *damaged*, download it again. Don't use
commands found online that remove security attributes.
</details>

<details>
<summary><b>Accessibility permission is missing, or ScreenHop is on in the list but still asks</b></summary>

Open **System Settings → Privacy & Security → Accessibility**. If ScreenHop is
listed but ScreenHop still shows the permission banner, macOS is holding a
permission for an older copy. Select **ScreenHop**, click **–** to remove it,
then click **Open Settings…** in ScreenHop and turn it on again.
</details>

<details>
<summary><b>A shortcut does nothing</b></summary>

- Check that **Enable ScreenHop** is on (General page or the menu).
- Open **Settings → Shortcuts**. An orange note means another app has the
  same shortcut. Record a different one.
- Shortcuts don't work while you're recording a shortcut in Settings.
- Some apps use the same key combination for their own command. Try the
  shortcut with a different app in front.
- Use the menu bar menu: if **Move Focused Window To** works but the shortcut
  doesn't, it's a shortcut conflict.
</details>

<details>
<summary><b>A Full Screen app doesn't move</b></summary>

ScreenHop uses the standard macOS Accessibility controls for Full Screen.
Most apps support them. A few apps, including some games and apps with their
own full-screen mode, don't. ScreenHop then shows *This app doesn't allow
moving its Full Screen window* and leaves the window alone. Other messages:

- *The app didn't leave Full Screen in time.* The app was busy. Try again.
- *Moved, but Full Screen couldn't be restored.* Press ⌃⌘F to enter Full Screen.
- *Only regular windows can be moved.* Dialogs, sheets and panels can't be moved.
</details>

<details>
<summary><b>A display is missing or has the wrong number</b></summary>

ScreenHop lists the displays macOS reports. Mirrored displays count as one.
Check *System Settings → Displays*. To change numbers, use
**Settings → Displays → Display Number**. **Identify Displays** shows which is
which.
</details>

<details>
<summary><b>Shortcuts stopped working after an update</b></summary>

Each new version of ScreenHop is, to macOS, a different app, because it isn't
signed with a paid Apple certificate. macOS then quietly stops honouring the
old Accessibility permission. Remove ScreenHop from **Privacy & Security →
Accessibility** with **–** and allow it again. Your settings and shortcuts are
kept.
</details>

<details>
<summary><b>ScreenHop and another window manager (Rectangle, Magnet, yabai, Hammerspoon…)</b></summary>

They can run together. If both use the same shortcut, only one of them gets
it, and ScreenHop warns you about it in Settings. Give one of them a
different shortcut. Avoid having two tools move the same window at the same
moment.
</details>

## Privacy and security

| | |
|---|---|
| **Permissions** | **Accessibility** only. ScreenHop needs it to read the position and Full Screen state of the active window, and to change them. No Screen Recording, Input Monitoring, or other permission. |
| **What it reads** | Window position, size, Full Screen state and whether it's a regular window. Never window contents, text, or keystrokes. Shortcuts are registered with macOS, so ScreenHop only hears its own shortcuts. |
| **Network** | None. ScreenHop contains no networking code, analytics, crash reporting, update checks or accounts. |
| **Data stored** | One settings file: `~/Library/Application Support/ScreenHop/settings.json` (your shortcuts, display numbers and names). |
| **System changes** | None, apart from the Accessibility permission and, if you turn it on, a Login Item. ScreenHop never changes macOS shortcuts or other apps' settings. |

See [SECURITY.md](SECURITY.md) to report a vulnerability.

## Uninstall

1. If **Launch at Login** is on, turn it off in **Settings → General**.
2. Click the ScreenHop menu bar icon and choose **Quit ScreenHop**.
3. In Finder, drag **ScreenHop** from **Applications** to the Trash.
4. Open **System Settings → Privacy & Security → Accessibility**, select
   **ScreenHop**, and click **–**.
5. Optional, to remove your settings: in Finder choose **Go → Go to Folder…**,
   enter `~/Library/Application Support/ScreenHop`, and drag only that
   **ScreenHop** folder to the Trash. It contains `settings.json` and, rarely,
   backup copies named `settings.corrupt-….json`.

That's everything ScreenHop stores.

## Development

ScreenHop is a native Swift app (AppKit + SwiftUI) built with Swift Package
Manager. It needs only the free Xcode Command Line Tools; Xcode itself is optional.

**Prerequisites:** macOS 13+, Command Line Tools with Swift 6
(`xcode-select --install`).

```sh
git clone https://github.com/Amir-Inbar/screenhop.git
cd screenhop
scripts/dev.sh test               # unit tests (Swift Testing)
scripts/test-safety.sh            # tests for the build scripts' path checks
scripts/dev.sh launch             # build build/dev/ScreenHop.app and open Settings
scripts/package.sh 1.0.0-beta.1   # universal app + DMG + checksum in build/release-…/
```

The development app has its own identity (`io.github.screenhop.dev`) and keeps
its settings inside the repository (`.build-local/appdata/`), so it never
touches an installed copy.

```
Sources/
  ScreenHopCore/   pure logic: displays, numbering, geometry, move engine,
                   shortcuts, settings, validation, PathGuard (unit tested)
  ScreenHopMac/    macOS adapters: Accessibility, displays, hotkeys, login item
  ScreenHop/       the menu bar app and settings window (SwiftUI)
  screenhop-poc/   command-line proof of concept for testing moves
Tests/             Swift Testing suites with fake windows, displays and clock
scripts/           dev.sh, package.sh, safety checks and their tests
docs/              architecture, security, release process, test checklist
```

- [Architecture](docs/architecture.md): how moves and Full Screen transitions work
- [Security and filesystem safety](docs/security.md): rules for every script
- [Release process](docs/release.md)
- [Manual test checklist](docs/manual-test-checklist.md)

## Design decisions

The reasoning behind the main choices, with the alternatives we rejected:

| Decision | Instead of | Why | ADR |
|---|---|---|---|
| Native Swift + SwiftPM | Bundled Hammerspoon, Python + PyObjC | Own app identity and Accessibility entry, no bundled runtime or telemetry, builds with the free Command Line Tools | [0001](docs/adr/0001-native-swift.md) |
| Pure `ScreenHopCore` behind `WindowHandle` / `DisplayProvider` / `Clock` protocols | Logic calling Accessibility and CoreGraphics directly | The move engine and numbering are unit-tested with fakes and run without monitors. The adapters stay thin. | [0002](docs/adr/0002-pure-core-with-platform-adapters.md) |
| Poll real window state with bounded timeouts | Fixed sleeps between Full Screen steps | Never claims a success it didn't observe. Fast apps finish fast. Failures are specific and recoverable. | [0003](docs/adr/0003-verify-state-instead-of-fixed-delays.md) |

See [docs/architecture.md](docs/architecture.md) for a diagram and the full
move algorithm.

## Contributing

Bug reports, ideas and pull requests are welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md). In short:

- **Report a bug** or **request a feature** with the
  [issue templates](https://github.com/Amir-Inbar/screenhop/issues/new/choose).
  Include your macOS version, monitor setup and the app you tried to move.
- **Pull requests:** keep them focused, run `scripts/dev.sh test` and
  `scripts/test-safety.sh`, and follow the
  [filesystem safety rules](docs/security.md). No recursive deletion in any
  script, ever.

## License and acknowledgments

ScreenHop is free and open source under the [MIT License](LICENSE).

It bundles no third-party code. See
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). Thanks to
[Hammerspoon](https://www.hammerspoon.org), which hosted the first prototype of
this idea. ScreenHop is an independent app and contains no Hammerspoon code.
