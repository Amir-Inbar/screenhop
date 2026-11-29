# ADR 0001: Build ScreenHop as a native Swift app

- **Status:** Accepted
- **Date:** 2026-11-14

## Context

ScreenHop started as a Hammerspoon (Lua) prototype. It worked because macOS
exposes a public Accessibility attribute, `AXFullScreen`, that lets another
process take a window out of native Full Screen and put it back. Every option
we considered calls that same attribute. The real differences are app
identity, permissions, size and toolchain.

## Options considered

| | Bundled Hammerspoon | Python + PyObjC | Native Swift |
|---|---|---|---|
| App identity / Accessibility (TCC) entry | Hammerspoon's own; renaming breaks the notarized signature | Can resolve to the Python binary | Own bundle ID, own TCC entry |
| Coexists with a user's own Hammerspoon | Shares prefs and permissions unless forked | Yes | Yes |
| Telemetry | Ships Sentry crash upload (opt-out) | None | None |
| Settings UI | `hs.webview` workaround | Verbose AppKit bridging | SwiftUI |
| Bundle size | ~20 MB + config | ~40–60 MB runtime | A few MB |
| Toolchain | Full Xcode to fork | py2app + signing every dylib | Free Command Line Tools |

## Decision

Write the app in Swift with SwiftPM, using only the Command Line Tools, so no
Xcode project is needed.

## Consequences

- ScreenHop has its own Accessibility permission entry and never interferes
  with an existing Hammerspoon install.
- No runtime or third-party code is bundled (see `THIRD-PARTY-NOTICES.md`).
- Building requires macOS. CI runs on a macOS runner.
- We give up Hammerspoon's scripting flexibility. Every behaviour has to be
  implemented and tested in Swift.
