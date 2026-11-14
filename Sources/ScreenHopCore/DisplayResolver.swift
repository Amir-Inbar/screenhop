/// Assigns stable, user-facing numbers to connected displays.
///
/// Rules:
/// 1. Saved assignments (display UUID -> number) are honored for connected
///    displays. Several saved displays may share a number (e.g. a "home" and
///    an "office" monitor both as Display 2) — that only matters when both are
///    connected at the same time.
/// 2. Conflicts among connected displays are resolved by default order; the
///    loser falls back to rule 3.
/// 3. Remaining displays get the smallest free number, in default order.
/// 4. Default order: built-in display first, then by physical arrangement
///    (left-to-right, then top-to-bottom), then UUID for determinism.
///
/// macOS display IDs/indices are never used for numbering.
public enum DisplayResolver {
    public static func assign(_ displays: [Display], saved: [String: Int] = [:]) -> [NumberedDisplay] {
        let ordered = displays.sorted(by: defaultOrder)
        var taken = Set<Int>()
        var result: [String: Int] = [:]

        for display in ordered {
            if let n = saved[display.uuid], n >= 1, !taken.contains(n) {
                taken.insert(n)
                result[display.uuid] = n
            }
        }
        var next = 1
        for display in ordered where result[display.uuid] == nil {
            while taken.contains(next) { next += 1 }
            taken.insert(next)
            result[display.uuid] = next
        }
        return ordered
            .compactMap { d in result[d.uuid].map { NumberedDisplay(number: $0, display: d) } }
            .sorted { $0.number < $1.number }
    }

    static func defaultOrder(_ a: Display, _ b: Display) -> Bool {
        if a.isBuiltin != b.isBuiltin { return a.isBuiltin }
        if a.bounds.minX != b.bounds.minX { return a.bounds.minX < b.bounds.minX }
        if a.bounds.minY != b.bounds.minY { return a.bounds.minY < b.bounds.minY }
        return a.uuid < b.uuid
    }
}

/// Where the user wants the window to go.
public enum MoveTarget: Equatable, Sendable {
    case number(Int)
    case next
    case previous

    /// Resolves the destination given the numbered displays and the window's
    /// current display UUID. Next/previous wrap around, in number order.
    public func resolve(in numbered: [NumberedDisplay], currentUUID: String) -> NumberedDisplay? {
        switch self {
        case .number(let n):
            return numbered.first { $0.number == n }
        case .next, .previous:
            guard !numbered.isEmpty,
                  let i = numbered.firstIndex(where: { $0.display.uuid == currentUUID }) else { return nil }
            let step = self == .next ? 1 : -1
            let j = (i + step + numbered.count) % numbered.count
            return numbered[j]
        }
    }
}
