// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ScreenHop",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "ScreenHop", targets: ["ScreenHop"]),
        .executable(name: "screenhop-poc", targets: ["screenhop-poc"]),
    ],
    targets: [
        // Pure logic: no AppKit, no Accessibility calls. Fully unit-testable.
        .target(name: "ScreenHopCore"),
        // macOS adapters: Accessibility (AX) windows, CoreGraphics displays.
        .target(name: "ScreenHopMac", dependencies: ["ScreenHopCore"]),
        // The menu bar app (Phase 3 shortcuts + Phase 4 UI).
        .executableTarget(name: "ScreenHop", dependencies: ["ScreenHopCore", "ScreenHopMac"]),
        // Phase 2 proof-of-concept command-line tool.
        .executableTarget(name: "screenhop-poc", dependencies: ["ScreenHopCore", "ScreenHopMac"]),
        .testTarget(name: "ScreenHopCoreTests", dependencies: ["ScreenHopCore"]),
    ],
    swiftLanguageModes: [.v5]
)
