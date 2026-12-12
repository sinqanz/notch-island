import AppKit
import SwiftUI

/// The notch geometry: a flat top flush with the screen edge, soft concave "shoulders"
/// that flow into the menu bar, and smooth rounded corners at the bottom.
enum IslandShape {
    /// How far a corner runs along its edges, relative to the radius you set.
    /// Together with `controlFactor` this gives a continuous ("squircle") curve like Apple's,
    /// instead of a plain circular arc.
    static let extentFactor: CGFloat = 1.5
    static let controlFactor: CGFloat = 0.19

    struct Metrics {
        var totalWidth: CGFloat
        var height: CGFloat
        var bodyWidth: CGFloat
        var topExtent: CGFloat
        var bottomExtent: CGFloat
    }

    static func metrics(bodyWidth: CGFloat, height: CGFloat, bottomRadius: CGFloat, topRadius: CGFloat) -> Metrics {
        let h = max(height, 1)
        let bw = max(bodyWidth, 1)
        let te = min(max(topRadius, 0) * extentFactor, h * 0.5)
        let be = max(0, min(max(bottomRadius, 0) * extentFactor, bw / 2, h - te))
        return Metrics(totalWidth: bw + 2 * te, height: h, bodyWidth: bw, topExtent: te, bottomExtent: be)
    }

    /// The outline in a y-up coordinate space. `origin` is the bottom-left corner of the bounding box.
    static func path(_ m: Metrics, origin: CGPoint = .zero) -> CGPath {
        let p = CGMutablePath()
        let W = m.totalWidth, H = m.height, te = m.topExtent, be = m.bottomExtent

        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x, y: origin.y + y) }

        /// Rounds off corner `c`. The current point is at `c - ext*d1`; the curve ends at `c + ext*d2`.
        func corner(_ c: CGPoint, _ d1: CGVector, _ d2: CGVector, _ ext: CGFloat) {
            guard ext > 0.01 else { p.addLine(to: c); return }
            let f = controlFactor
            p.addCurve(
                to: CGPoint(x: c.x + d2.dx * ext, y: c.y + d2.dy * ext),
                control1: CGPoint(x: c.x - d1.dx * ext * f, y: c.y - d1.dy * ext * f),
                control2: CGPoint(x: c.x + d2.dx * ext * f, y: c.y + d2.dy * ext * f)
            )
        }

        let right = CGVector(dx: 1, dy: 0), down = CGVector(dx: 0, dy: -1), up = CGVector(dx: 0, dy: 1)

        p.move(to: pt(0, H))
        corner(pt(te, H), right, down, te)              // left shoulder (concave)
        p.addLine(to: pt(te, be))
        corner(pt(te, 0), down, right, be)              // bottom left
        p.addLine(to: pt(W - te - be, 0))
        corner(pt(W - te, 0), right, up, be)            // bottom right
        p.addLine(to: pt(W - te, H - te))
        corner(pt(W - te, H), up, right, te)            // right shoulder (concave)
        p.closeSubpath()
        return p
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    var isBuiltIn: Bool {
        guard let id = displayID else { return false }
        return CGDisplayIsBuiltin(id) != 0
    }

    /// The size of the real notch, if the screen has one. Otherwise the size of the notch on a
    /// 14-inch MacBook Pro in real millimetres, so it's physically the same size on every display.
    var naturalNotchSize: CGSize {
        if safeAreaInsets.top > 0, let l = auxiliaryTopLeftArea, let r = auxiliaryTopRightArea {
            let w = frame.width - l.width - r.width
            if w > 20 { return CGSize(width: w, height: safeAreaInsets.top) }
        }
        if let id = displayID {
            let mm = CGDisplayScreenSize(id)
            if mm.width > 150, mm.width < 2500 {
                let pointsPerMM = frame.width / mm.width
                return CGSize(width: (RealNotch.widthMM * pointsPerMM).rounded(),
                              height: (RealNotch.heightMM * pointsPerMM).rounded())
            }
        }
        let w = (frame.width * 0.118).rounded()
        return CGSize(width: w, height: (w / 6.0).rounded())
    }
}

/// The notch as a SwiftUI shape. The rect is the whole bounding box, shoulders included;
/// SwiftUI animates its size and both radii.
struct NotchShape: Shape {
    var bottomRadius: CGFloat
    var topRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(bottomRadius, topRadius) }
        set { bottomRadius = newValue.first; topRadius = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        guard rect.width > 1, rect.height > 1 else { return Path() }
        let te = min(max(topRadius, 0) * IslandShape.extentFactor, rect.height * 0.5)
        let m = IslandShape.metrics(bodyWidth: max(rect.width - 2 * te, 1), height: rect.height,
                                    bottomRadius: bottomRadius, topRadius: topRadius)
        // IslandShape draws y-up; flip it into SwiftUI's y-down space.
        var flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1,
                                     tx: rect.minX + (rect.width - m.totalWidth) / 2, ty: rect.maxY)
        guard let cg = IslandShape.path(m).copy(using: &flip) else { return Path() }
        return Path(cg)
    }
}
