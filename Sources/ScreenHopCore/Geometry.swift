import CoreGraphics

/// How a (non-full-screen) window is laid out on its display.
public enum WindowLayout: String, Equatable, Sendable {
    /// Free-floating window.
    case normal
    /// Fills the display's visible area (zoomed / "Fill").
    case maximized
    /// Snapped to a half or quarter of the visible area (macOS tiling or a
    /// window manager).
    case tiled
    /// Native macOS Full Screen (own Space).
    case fullScreen
}

public enum Geometry {
    /// Tolerance in points when comparing window edges to display edges.
    public static let edgeTolerance: CGFloat = 8

    /// The display showing the largest part of `frame`; falls back to the
    /// display whose center is nearest when there is no overlap.
    public static func display(for frame: CGRect, in displays: [NumberedDisplay]) -> NumberedDisplay? {
        let best = displays.max { area($0.display.bounds.intersection(frame)) < area($1.display.bounds.intersection(frame)) }
        if let best, area(best.display.bounds.intersection(frame)) > 0 { return best }
        let c = center(frame)
        return displays.min { distance(center($0.display.bounds), c) < distance(center($1.display.bounds), c) }
    }

    public static func classify(_ frame: CGRect, visible: CGRect) -> WindowLayout {
        let t = edgeTolerance
        let left = abs(frame.minX - visible.minX) <= t
        let right = abs(frame.maxX - visible.maxX) <= t
        let top = abs(frame.minY - visible.minY) <= t
        let bottom = abs(frame.maxY - visible.maxY) <= t
        if left && right && top && bottom { return .maximized }
        let aligned = [left, right, top, bottom].filter { $0 }.count
        if aligned >= 3 { return .tiled } // halves
        let halfW = abs(frame.width - visible.width / 2) <= t
        let halfH = abs(frame.height - visible.height / 2) <= t
        if aligned == 2, (left != right), (top != bottom), halfW, halfH { return .tiled } // quarters
        return .normal
    }

    /// Computes the destination frame for a window moved between displays.
    /// * maximized/tiled: proportional mapping (left half stays left half).
    /// * normal: keep size (shrunk if needed), keep relative center position,
    ///   clamp fully inside the destination's visible area.
    public static func map(_ frame: CGRect, layout: WindowLayout, from source: CGRect, to dest: CGRect) -> CGRect {
        switch layout {
        case .maximized, .tiled, .fullScreen:
            let sx = dest.width / max(source.width, 1)
            let sy = dest.height / max(source.height, 1)
            return CGRect(x: dest.minX + (frame.minX - source.minX) * sx,
                          y: dest.minY + (frame.minY - source.minY) * sy,
                          width: frame.width * sx,
                          height: frame.height * sy).roundedToPoints
        case .normal:
            let w = min(frame.width, dest.width)
            let h = min(frame.height, dest.height)
            let rx = (center(frame).x - source.minX) / max(source.width, 1)
            let ry = (center(frame).y - source.minY) / max(source.height, 1)
            var x = dest.minX + rx * dest.width - w / 2
            var y = dest.minY + ry * dest.height - h / 2
            x = min(max(x, dest.minX), dest.maxX - w)
            y = min(max(y, dest.minY), dest.maxY - h)
            return CGRect(x: x, y: y, width: w, height: h).roundedToPoints
        }
    }

    static func area(_ r: CGRect) -> CGFloat { r.isNull || r.isEmpty ? 0 : r.width * r.height }
    static func center(_ r: CGRect) -> CGPoint { CGPoint(x: r.midX, y: r.midY) }
    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
}

extension CGRect {
    /// Origin and size rounded to the nearest whole point. (`integral` rounds
    /// outward, which turns a computed 1414.9999 into 1416.)
    var roundedToPoints: CGRect {
        CGRect(x: origin.x.rounded(), y: origin.y.rounded(),
               width: size.width.rounded(), height: size.height.rounded())
    }
}
