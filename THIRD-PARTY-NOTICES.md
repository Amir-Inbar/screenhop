# Third-party notices

ScreenHop is released under the MIT License (see `LICENSE`).

## Bundled third-party code

**None.** The ScreenHop app contains only ScreenHop's own source code. It
links against system frameworks that ship with macOS (AppKit, SwiftUI,
ApplicationServices/Accessibility, Carbon, CoreGraphics, ServiceManagement)
and the Swift runtime that is part of macOS. None of these are redistributed
in the app or the disk image.

The app has no package dependencies (see `Package.swift`).

## Acknowledgments

- **Hammerspoon** (MIT License, https://www.hammerspoon.org): an early,
  private prototype of the idea was a Hammerspoon script. ScreenHop is an
  independent Swift application and contains no Hammerspoon code.
- SF Symbols are drawn by macOS at runtime and are not redistributed.

## Development tools (not distributed)

- Swift and SwiftPM (Apache License 2.0 with Runtime Library Exception),
  used to build ScreenHop.
- Swift Testing, used for the unit tests.
