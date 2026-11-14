import CoreGraphics
import Testing
@testable import ScreenHopCore

@Suite("DisplayResolver")
struct DisplayResolverTests {
    func numbers(_ list: [NumberedDisplay]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: list.map { ($0.display.uuid, $0.number) })
    }

    @Test func builtinIsOneThenLeftToRight() {
        let r = DisplayResolver.assign([rightMonitor, leftMonitor, builtin])
        #expect(numbers(r) == ["BUILTIN": 1, "LEFT": 2, "RIGHT": 3])
        #expect(r.map(\.number) == [1, 2, 3])
    }

    @Test func noDisplays() {
        #expect(DisplayResolver.assign([]).isEmpty)
    }

    @Test func orderIndependentOfInputOrderAndDisplayID() {
        var shuffled = rightMonitor; shuffled.displayID = 99
        let a = numbers(DisplayResolver.assign([builtin, leftMonitor, shuffled]))
        let b = numbers(DisplayResolver.assign([shuffled, builtin, leftMonitor]))
        #expect(a == b)
    }

    @Test func savedAssignmentsWin() {
        let r = DisplayResolver.assign([builtin, leftMonitor, rightMonitor], saved: ["RIGHT": 2])
        #expect(numbers(r) == ["BUILTIN": 1, "RIGHT": 2, "LEFT": 3])
    }

    @Test func savedAssignmentSurvivesReconnect() {
        let saved = ["RIGHT": 3]
        // Right monitor unplugged: its number is not reused unexpectedly by the saved map.
        #expect(numbers(DisplayResolver.assign([builtin], saved: saved)) == ["BUILTIN": 1])
        // Reconnected: back to 3.
        #expect(numbers(DisplayResolver.assign([builtin, rightMonitor], saved: saved)) == ["BUILTIN": 1, "RIGHT": 3])
    }

    @Test func conflictingSavedNumbersResolvedByDefaultOrder() {
        let r = DisplayResolver.assign([builtin, leftMonitor, rightMonitor], saved: ["LEFT": 2, "RIGHT": 2])
        #expect(numbers(r) == ["BUILTIN": 1, "LEFT": 2, "RIGHT": 3])
    }

    @Test func invalidSavedNumbersIgnored() {
        let r = DisplayResolver.assign([builtin, rightMonitor], saved: ["RIGHT": 0, "BUILTIN": -4])
        #expect(numbers(r) == ["BUILTIN": 1, "RIGHT": 2])
    }

    @Test func noBuiltinDisplay() {
        let r = DisplayResolver.assign([rightMonitor, leftMonitor])
        #expect(numbers(r) == ["LEFT": 1, "RIGHT": 2])
    }

    @Test func targetResolution() {
        let n = DisplayResolver.assign([builtin, leftMonitor, rightMonitor])
        #expect(MoveTarget.number(3).resolve(in: n, currentUUID: "BUILTIN")?.display.uuid == "RIGHT")
        #expect(MoveTarget.number(7).resolve(in: n, currentUUID: "BUILTIN") == nil)
        #expect(MoveTarget.next.resolve(in: n, currentUUID: "BUILTIN")?.display.uuid == "LEFT")
        #expect(MoveTarget.next.resolve(in: n, currentUUID: "RIGHT")?.display.uuid == "BUILTIN") // wraps
        #expect(MoveTarget.previous.resolve(in: n, currentUUID: "BUILTIN")?.display.uuid == "RIGHT") // wraps
        #expect(MoveTarget.next.resolve(in: n, currentUUID: "GONE") == nil)
    }
}

@Suite("Geometry")
struct GeometryTests {
    let visible = CGRect(x: 0, y: 33, width: 1728, height: 1020)

    @Test func classifiesLayouts() {
        #expect(Geometry.classify(visible, visible: visible) == .maximized)
        #expect(Geometry.classify(CGRect(x: 0, y: 33, width: 864, height: 1020), visible: visible) == .tiled)
        #expect(Geometry.classify(CGRect(x: 864, y: 543, width: 864, height: 510), visible: visible) == .tiled)
        #expect(Geometry.classify(CGRect(x: 200, y: 200, width: 800, height: 600), visible: visible) == .normal)
    }

    @Test func findsDisplayByLargestOverlap() {
        let n = DisplayResolver.assign([builtin, rightMonitor])
        let straddling = CGRect(x: 1500, y: 100, width: 800, height: 400) // mostly on RIGHT
        #expect(Geometry.display(for: straddling, in: n)?.display.uuid == "RIGHT")
        let offscreen = CGRect(x: 9000, y: 9000, width: 10, height: 10)
        #expect(Geometry.display(for: offscreen, in: n)?.display.uuid == "RIGHT") // nearest
    }

    @Test func mapsTiledProportionally() {
        let leftHalf = CGRect(x: 0, y: 33, width: 864, height: 1020)
        let mapped = Geometry.map(leftHalf, layout: .tiled, from: visible, to: rightMonitor.visibleFrame)
        #expect(mapped == CGRect(x: 1728, y: -175, width: 1280, height: 1415))
    }

    @Test func mapsNormalKeepingSizeAndStayingInside() {
        let w = CGRect(x: 100, y: 100, width: 800, height: 600)
        let mapped = Geometry.map(w, layout: .normal, from: visible, to: rightMonitor.visibleFrame)
        #expect(mapped.size == w.size)
        #expect(rightMonitor.visibleFrame.contains(mapped))
    }

    @Test func mapsOversizedNormalWindowByShrinking() {
        let huge = CGRect(x: 1728, y: -175, width: 2560, height: 1415)
        let mapped = Geometry.map(huge, layout: .normal, from: rightMonitor.visibleFrame, to: visible)
        #expect(visible.contains(mapped))
    }
}
