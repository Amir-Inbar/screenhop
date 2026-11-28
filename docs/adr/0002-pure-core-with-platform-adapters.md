# ADR 0002: Keep the logic in a pure core module behind protocols

- **Status:** Accepted
- **Date:** 2026-11-14

## Context

The interesting logic is display numbering, frame mapping and the Full Screen
state machine. Code that talks to Accessibility, CoreGraphics and Carbon
directly can only be exercised on a real Mac with real windows and monitors,
and it's slow and flaky to test. Multi-monitor hardware isn't available in CI.

## Decision

Split the package into three layers:

- `ScreenHopCore`: no AppKit, no Accessibility calls. It depends on small
  protocols: `WindowHandle` (a window), `DisplayProvider` (connected displays)
  and `Clock` (time and sleeping).
- `ScreenHopMac`: thin adapters that implement those protocols with
  `AXUIElement`, CoreGraphics/`NSScreen` and Carbon hotkeys.
- `ScreenHop`: the menu bar app (AppKit + SwiftUI), wiring the two together.

Tests target `ScreenHopCore` only, using fake windows, fake displays and a fake
clock (`Tests/ScreenHopCoreTests/Fakes.swift`).

## Consequences

- The move engine, numbering, geometry, shortcut validation and settings
  persistence are unit-tested deterministically. The fake clock makes timeout
  paths run instantly.
- The adapters aren't unit-tested. They're kept deliberately thin and are
  covered by `docs/manual-test-checklist.md`.
- The fakes only behave the way we believe macOS behaves. Real hardware can
  still disagree, which is why the README states what hasn't been verified on
  physical monitors yet.
