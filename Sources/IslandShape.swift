import AppKit

/// Geometrie der Notch: oben bündig mit dem Bildschirmrand, oben links/rechts
/// sanft nach außen auslaufende „Schultern“ (konkav) und unten weich gerundete Ecken.
enum IslandShape {
    /// Wie weit eine Ecke entlang der Kanten ausläuft, relativ zum eingestellten Radius.
    /// Zusammen mit `controlFactor` ergibt das eine kontinuierliche („Squircle“-)Rundung
    /// wie bei Apple statt eines harten Kreisbogens.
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

    /// Pfad im y-nach-oben-Koordinatensystem. `origin` ist die linke untere Ecke der Bounding-Box.
    static func path(_ m: Metrics, origin: CGPoint = .zero) -> CGPath {
        let p = CGMutablePath()
        let W = m.totalWidth, H = m.height, te = m.topExtent, be = m.bottomExtent

        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x, y: origin.y + y) }

        /// Rundet die Ecke `c` ab. Der aktuelle Punkt liegt bei `c - ext*d1`, das Ende bei `c + ext*d2`.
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
        corner(pt(te, H), right, down, te)              // linke Schulter (konkav)
        p.addLine(to: pt(te, be))
        corner(pt(te, 0), down, right, be)              // links unten
        p.addLine(to: pt(W - te - be, 0))
        corner(pt(W - te, 0), right, up, be)            // rechts unten
        p.addLine(to: pt(W - te, H - te))
        corner(pt(W - te, H), up, right, te)            // rechte Schulter (konkav)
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

    /// Größe der echten Notch, falls vorhanden. Sonst so groß wie die Notch eines 14"-MacBook-Pro
    /// in echten Millimetern – auf jedem Display physisch gleich groß.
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
