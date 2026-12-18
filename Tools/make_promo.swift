// Draws the README and website images: banner, hero (light + dark), the social preview and,
// given the island renders, pictures of each part of the island on a blue wallpaper.
//
//   "build/Notch Island.app/Contents/MacOS/NotchIsland" --render-island build
//   swift Tools/make_promo.swift <out-dir> <icon-1024.png> [<folder with island-*.png>]
//
// The hero shows a 13-inch MacBook Pro (2017) in its real proportions, with the island
// drawn true to scale on a 1680 × 1050 pt display.
import AppKit
import CoreImage

let args = CommandLine.arguments
guard args.count >= 3 else {
    print("usage: make_promo.swift <out-dir> <icon-1024.png> [<folder with island-*.png>]")
    exit(1)
}
let outDir = URL(fileURLWithPath: args[1])
let icon = NSImage(contentsOfFile: args[2])!
/// The open island as the app draws it (rendered at 3×, 60 × 40 pt of margin around it).
let openIsland = args.count > 3 ? NSImage(contentsOfFile: args[3] + "/island-expanded.png") : nil

// MARK: - Helpers

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func render(_ w: Int, _ h: Int, _ draw: (CGContext, CGFloat, CGFloat) -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let g = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = g
    g.imageInterpolation = .high
    draw(g.cgContext, CGFloat(w), CGFloat(h))
    g.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func save(_ rep: NSBitmapImageRep, _ name: String) {
    let url = outDir.appendingPathComponent(name)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
    print("✓ \(url.path)")
}

func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, kern: CGFloat = 0) -> NSAttributedString {
    NSAttributedString(string: s, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .kern: kern,
    ])
}

/// Draws `a` horizontally centred at `cx`, with the top of its line box `top` pixels below the top edge.
func drawCentered(_ a: NSAttributedString, cx: CGFloat, top: CGFloat, height H: CGFloat) {
    let s = a.size()
    a.draw(at: CGPoint(x: cx - s.width / 2, y: H - top - s.height))
}

func gradient(_ colors: [NSColor], _ locs: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors.map(\.cgColor) as CFArray, locations: locs)!
}
let extend: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

func vertical(_ ctx: CGContext, _ colors: [NSColor], _ locs: [CGFloat], top: CGFloat, bottom: CGFloat) {
    ctx.drawLinearGradient(gradient(colors, locs), start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: bottom), options: extend)
}

/// A rounded rectangle with separate radii for the top and bottom corners (y-up).
func roundedRect(_ r: CGRect, top: CGFloat, bottom: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: r.minX, y: r.minY + bottom))
    p.addLine(to: CGPoint(x: r.minX, y: r.maxY - top))
    p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX + top, y: r.maxY), radius: top)
    p.addLine(to: CGPoint(x: r.maxX - top, y: r.maxY))
    p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX, y: r.maxY - top), radius: top)
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY + bottom))
    p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX - bottom, y: r.minY), radius: bottom)
    p.addLine(to: CGPoint(x: r.minX + bottom, y: r.minY))
    p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX, y: r.minY + bottom), radius: bottom)
    p.closeSubpath()
    return p
}

/// Draws only the soft shadow of `path`, not the path itself.
func softShadow(_ ctx: CGContext, _ path: CGPath, blur: CGFloat, color: NSColor) {
    ctx.saveGState()
    let shift: CGFloat = 20000
    ctx.setShadow(offset: CGSize(width: 0, height: -shift), blur: blur, color: color.cgColor)
    ctx.translateBy(x: 0, y: shift)
    ctx.addPath(path)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()
}

/// Same geometry as the app (Sources/IslandShape.swift): flat top, concave shoulders, smooth bottom corners.
func notchPath(body: CGFloat, height H: CGFloat, bottom: CGFloat, top: CGFloat, topCenter: CGPoint) -> CGPath {
    let k: CGFloat = 1.5, f: CGFloat = 0.19
    let te = min(top * k, H / 2), be = min(bottom * k, body / 2, H - te)
    let W = body + 2 * te
    let ox = topCenter.x - W / 2, oy = topCenter.y - H
    let p = CGMutablePath()
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x, y: oy + y) }
    func corner(_ c: CGPoint, _ d1: CGVector, _ d2: CGVector, _ e: CGFloat) {
        p.addCurve(to: CGPoint(x: c.x + d2.dx * e, y: c.y + d2.dy * e),
                   control1: CGPoint(x: c.x - d1.dx * e * f, y: c.y - d1.dy * e * f),
                   control2: CGPoint(x: c.x + d2.dx * e * f, y: c.y + d2.dy * e * f))
    }
    let r = CGVector(dx: 1, dy: 0), d = CGVector(dx: 0, dy: -1), u = CGVector(dx: 0, dy: 1)
    p.move(to: pt(0, H))
    corner(pt(te, H), r, d, te); p.addLine(to: pt(te, be))
    corner(pt(te, 0), d, r, be); p.addLine(to: pt(W - te - be, 0))
    corner(pt(W - te, 0), r, u, be); p.addLine(to: pt(W - te, H - te))
    corner(pt(W - te, H), u, r, te)
    p.closeSubpath()
    return p
}

// MARK: - Wallpaper

/// A bright, soft wallpaper in the blue of Notch Island 4: light at the top so the black island stands out,
/// flowing waves below.
func makeWallpaper(width: Int, height: Int) -> CGImage {
    let rep = render(width, height) { ctx, W, H in
        vertical(ctx, [rgb(0xDDEBFF), rgb(0xA9CBFF), rgb(0x5C97FF), rgb(0x2D5DE0), rgb(0x10257A)],
                 [0, 0.22, 0.48, 0.72, 1], top: H, bottom: 0)
        ctx.drawRadialGradient(gradient([rgb(0xFFFFFF, 0.55), rgb(0xFFFFFF, 0)], [0, 1]),
                               startCenter: CGPoint(x: W / 2, y: H), startRadius: 0,
                               endCenter: CGPoint(x: W / 2, y: H), endRadius: W * 0.55, options: [])

        func y(_ fromTop: CGFloat) -> CGFloat { H * (1 - fromTop) }
        func wave(_ l: CGFloat, _ c1: CGPoint, _ c2: CGPoint, _ r: CGFloat) -> CGMutablePath {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -10, y: y(l)))
            p.addCurve(to: CGPoint(x: W + 10, y: y(r)),
                       control1: CGPoint(x: W * c1.x, y: y(c1.y)), control2: CGPoint(x: W * c2.x, y: y(c2.y)))
            return p
        }
        func fill(_ edge: CGMutablePath, _ colors: [NSColor], from: CGFloat) {
            let p = edge.mutableCopy()!
            p.addLine(to: CGPoint(x: W + 10, y: -10)); p.addLine(to: CGPoint(x: -10, y: -10)); p.closeSubpath()
            ctx.saveGState(); ctx.addPath(p); ctx.clip()
            vertical(ctx, colors, [0, 1], top: y(from), bottom: 0)
            ctx.restoreGState()
        }

        let a = wave(0.60, CGPoint(x: 0.30, y: 0.40), CGPoint(x: 0.62, y: 0.74), 0.40)
        fill(a, [rgb(0xFFFFFF, 0.32), rgb(0xFFFFFF, 0)], from: 0.40)
        ctx.addPath(a); ctx.setStrokeColor(rgb(0xFFFFFF, 0.55).cgColor); ctx.setLineWidth(2); ctx.strokePath()

        let b = wave(0.76, CGPoint(x: 0.36, y: 0.62), CGPoint(x: 0.66, y: 0.88), 0.62)
        fill(b, [rgb(0x3A72EC, 0.55), rgb(0x16318F, 0.9)], from: 0.62)

        let c = wave(0.91, CGPoint(x: 0.42, y: 0.80), CGPoint(x: 0.72, y: 0.99), 0.83)
        fill(c, [rgb(0x142B84, 0.9), rgb(0x07113A)], from: 0.80)
    }
    let ci = CIImage(cgImage: rep.cgImage!)
    let soft = ci.clampedToExtent().applyingGaussianBlur(sigma: 1.6 * CGFloat(width) / 1063).cropped(to: ci.extent)
    return CIContext().createCGImage(soft, from: ci.extent)!
}

// MARK: - MacBook Pro 13-inch (2017), front view

struct Finish {
    let rim: [NSColor], deck: NSColor, front: [NSColor], notch: [NSColor]
}
let silver = Finish(rim: [rgb(0xEDEDF0), rgb(0xB9B9BF)], deck: rgb(0xF4F4F6),
                    front: [rgb(0xDCDCE0), rgb(0xA9A9AF), rgb(0x8A8A90)], notch: [rgb(0xB4B4BA), rgb(0xD0D0D5)])
let spaceGray = Finish(rim: [rgb(0x9A9AA0), rgb(0x5E5E64)], deck: rgb(0xA8A8AE),
                       front: [rgb(0x86868C), rgb(0x5F5F65), rgb(0x47474C)], notch: [rgb(0x55555B), rgb(0x707076)])

func drawMacBook(_ ctx: CGContext, lidTopCenter: CGPoint, lidWidth: CGFloat, finish: Finish,
                 wallpaper: CGImage, shadow: NSColor, island: NSImage? = nil) {
    let mm = lidWidth / 304.1                       // the real lid is 304.1 × 212.4 mm
    let lid = CGRect(x: lidTopCenter.x - lidWidth / 2, y: lidTopCenter.y - 212.4 * mm, width: lidWidth, height: 212.4 * mm)

    // Base and hinge geometry
    let hingeH = 2.4 * mm
    let baseW = lidWidth * 1.085, baseH = 8.2 * mm
    let base = CGRect(x: lid.midX - baseW / 2, y: lid.minY - hingeH - baseH, width: baseW, height: baseH)

    // Shadow on the table
    softShadow(ctx, CGPath(ellipseIn: CGRect(x: base.minX + 30, y: base.minY - 14, width: base.width - 60, height: 26), transform: nil),
               blur: 46, color: shadow)

    // Lid: aluminium edge, then the black glass
    let outer = roundedRect(lid, top: 7.5 * mm, bottom: 1.5 * mm)
    ctx.saveGState(); ctx.addPath(outer); ctx.clip()
    vertical(ctx, finish.rim, [0, 1], top: lid.maxY, bottom: lid.minY)
    ctx.restoreGState()
    let glass = lid.insetBy(dx: 0.9 * mm, dy: 0.9 * mm)
    let glassPath = roundedRect(glass, top: 6.6 * mm, bottom: 0.8 * mm)
    ctx.saveGState(); ctx.addPath(glassPath); ctx.clip()
    vertical(ctx, [rgb(0x18181B), rgb(0x0A0A0C), rgb(0x060607)], [0, 0.5, 1], top: glass.maxY, bottom: glass.minY)
    ctx.restoreGState()

    // Display: 286.1 × 178.8 mm, 9 mm from the sides, 10 mm from the top
    let screen = CGRect(x: lid.minX + 9 * mm, y: lid.maxY - 10 * mm - 178.8 * mm, width: 286.1 * mm, height: 178.8 * mm)
    ctx.draw(wallpaper, in: screen)
    let ui = screen.width / 1680

    // Menu bar
    let mbH = 24 * ui
    let mb = CGRect(x: screen.minX, y: screen.maxY - mbH, width: screen.width, height: mbH)
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.38).cgColor); ctx.fill(mb)
    let ink = NSColor.black.withAlphaComponent(0.82)
    var x = mb.minX + 18 * ui
    let textY = mb.midY - 8.2 * ui
    for (i, item) in ["Notch Island", "File", "Edit", "View", "Window", "Help"].enumerated() {
        let a = text(item, 13.5 * ui, i == 0 ? .bold : .regular, ink)
        a.draw(at: CGPoint(x: x, y: textY))
        x += a.size().width + 19 * ui
    }
    let clock = text("Fri 11 Dec  18:58", 13.5 * ui, .regular, ink)
    let cx = mb.maxX - 18 * ui - clock.size().width
    clock.draw(at: CGPoint(x: cx, y: textY))
    ctx.setStrokeColor(ink.cgColor); ctx.setFillColor(ink.cgColor); ctx.setLineWidth(1.3 * ui)
    let bat = CGRect(x: cx - 44 * ui, y: mb.midY - 5.5 * ui, width: 24 * ui, height: 11 * ui)
    ctx.addPath(CGPath(roundedRect: bat, cornerWidth: 3 * ui, cornerHeight: 3 * ui, transform: nil)); ctx.strokePath()
    ctx.fill(bat.insetBy(dx: 2.4 * ui, dy: 2.4 * ui).divided(atDistance: 14 * ui, from: .minXEdge).slice)
    ctx.fill(CGRect(x: bat.maxX + 1 * ui, y: bat.midY - 2 * ui, width: 2 * ui, height: 4 * ui))
    let ic = CGRect(x: bat.minX - 36 * ui, y: mb.midY - 7 * ui, width: 20 * ui, height: 14 * ui)
    ctx.addPath(CGPath(roundedRect: ic.insetBy(dx: 1.5 * ui, dy: 1.5 * ui), cornerWidth: 2.5 * ui, cornerHeight: 2.5 * ui, transform: nil))
    ctx.strokePath()
    ctx.addPath(notchPath(body: 7 * ui, height: 4.2 * ui, bottom: 1.2 * ui, top: 0.8 * ui,
                          topCenter: CGPoint(x: ic.midX, y: ic.maxY - 1.5 * ui)))
    ctx.fillPath()

    // The island, true to scale: either the open player as rendered by the app, or the closed notch (217 × 38 pt)
    if let island, let rep = island.representations.first {
        let w = CGFloat(rep.pixelsWide) / 3 * ui, h = CGFloat(rep.pixelsHigh) / 3 * ui
        ctx.saveGState(); ctx.clip(to: screen.insetBy(dx: 0, dy: -1))
        island.draw(in: CGRect(x: screen.midX - w / 2, y: screen.maxY + 0.5 - h, width: w, height: h),
                    from: .zero, operation: .sourceOver, fraction: 1)
        ctx.restoreGState()
    } else {
        ctx.addPath(notchPath(body: 217 * ui, height: 38 * ui, bottom: 11 * ui, top: 6 * ui,
                              topCenter: CGPoint(x: screen.midX, y: screen.maxY + 0.5)))
        ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
    }

    // A faint reflection across the glass
    ctx.saveGState(); ctx.addPath(glassPath); ctx.clip()
    ctx.drawLinearGradient(gradient([rgb(0xFFFFFF, 0.06), rgb(0xFFFFFF, 0.02), rgb(0xFFFFFF, 0)], [0, 0.5, 1]),
                           start: CGPoint(x: glass.minX, y: glass.maxY),
                           end: CGPoint(x: glass.minX + glass.width * 0.35, y: glass.maxY - glass.height * 0.7),
                           options: [])
    ctx.restoreGState()

    // Camera in the top bezel
    let cam = CGPoint(x: lid.midX, y: lid.maxY - 5 * mm)
    ctx.setFillColor(rgb(0x1A1C22).cgColor)
    ctx.fillEllipse(in: CGRect(x: cam.x - 1.2 * mm, y: cam.y - 1.2 * mm, width: 2.4 * mm, height: 2.4 * mm))
    ctx.setFillColor(rgb(0x2C3444).cgColor)
    ctx.fillEllipse(in: CGRect(x: cam.x - 0.5 * mm, y: cam.y - 0.5 * mm, width: 1.0 * mm, height: 1.0 * mm))

    // Hinge
    let hinge = CGRect(x: lid.minX + 3 * mm, y: lid.minY - hingeH, width: lid.width - 6 * mm, height: hingeH)
    ctx.saveGState(); ctx.clip(to: hinge)
    vertical(ctx, [rgb(0x2A2A2E), rgb(0x0E0E10)], [0, 1], top: hinge.maxY, bottom: hinge.minY)
    ctx.restoreGState()

    // Base: thin deck edge on top, then the front face with rounded ends
    let r = baseH * 0.62
    let bp = CGMutablePath()
    bp.move(to: CGPoint(x: base.minX, y: base.maxY))
    bp.addLine(to: CGPoint(x: base.maxX, y: base.maxY))
    bp.addCurve(to: CGPoint(x: base.maxX - r * 1.6, y: base.minY),
                control1: CGPoint(x: base.maxX, y: base.minY + r * 0.35), control2: CGPoint(x: base.maxX - r * 0.4, y: base.minY))
    bp.addLine(to: CGPoint(x: base.minX + r * 1.6, y: base.minY))
    bp.addCurve(to: CGPoint(x: base.minX, y: base.maxY),
                control1: CGPoint(x: base.minX + r * 0.4, y: base.minY), control2: CGPoint(x: base.minX, y: base.minY + r * 0.35))
    bp.closeSubpath()
    ctx.saveGState(); ctx.addPath(bp); ctx.clip()
    vertical(ctx, finish.front, [0, 0.55, 1], top: base.maxY, bottom: base.minY)
    ctx.setFillColor(finish.deck.cgColor)
    ctx.fill(CGRect(x: base.minX, y: base.maxY - 1.1 * mm, width: base.width, height: 1.1 * mm))
    // Thumb scoop in the middle of the front edge
    let scoopW = 38 * mm, scoopH = 3.6 * mm
    let scoop = CGMutablePath()
    scoop.move(to: CGPoint(x: base.midX - scoopW / 2, y: base.maxY))
    scoop.addCurve(to: CGPoint(x: base.midX, y: base.maxY - scoopH),
                   control1: CGPoint(x: base.midX - scoopW * 0.38, y: base.maxY), control2: CGPoint(x: base.midX - scoopW * 0.3, y: base.maxY - scoopH))
    scoop.addCurve(to: CGPoint(x: base.midX + scoopW / 2, y: base.maxY),
                   control1: CGPoint(x: base.midX + scoopW * 0.3, y: base.maxY - scoopH), control2: CGPoint(x: base.midX + scoopW * 0.38, y: base.maxY))
    scoop.closeSubpath()
    ctx.addPath(scoop); ctx.clip()
    vertical(ctx, finish.notch, [0, 1], top: base.maxY, bottom: base.maxY - scoopH)
    ctx.restoreGState()

    // Rubber feet
    ctx.setFillColor(rgb(0x2E2E33).cgColor)
    for fx in [base.minX + 24 * mm, base.maxX - 24 * mm] {
        ctx.fill(CGRect(x: fx - 4.5 * mm, y: base.minY - 0.6 * mm, width: 9 * mm, height: 0.6 * mm))
    }
}

func drawIcon(_ ctx: CGContext, in r: CGRect) {
    icon.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1)
}

// MARK: - Hero (1840 × 1300)

struct Theme {
    let name: String
    let bgTop: NSColor, bgBottom: NSColor, glow: NSColor
    let title: NSColor, subtitle: NSColor
    let finish: Finish, shadow: NSColor
}
let themes = [
    Theme(name: "light", bgTop: rgb(0xFFFFFF), bgBottom: rgb(0xECEFF5), glow: rgb(0xBFD7FF, 0.6),
          title: rgb(0x1D1D1F), subtitle: rgb(0x6E6E73), finish: silver, shadow: rgb(0x000000, 0.38)),
    Theme(name: "dark", bgTop: rgb(0x0F1525), bgBottom: rgb(0x04060B), glow: rgb(0x2E6BFF, 0.35),
          title: rgb(0xF5F5F7), subtitle: rgb(0xA1A1A6), finish: spaceGray, shadow: rgb(0x000000, 0.9)),
]

let wallpaper = makeWallpaper(width: 1063, height: 664)   // display size at a 1200 px lid

for t in themes {
    let rep = render(1840, 1300) { ctx, W, H in
        vertical(ctx, [t.bgTop, t.bgBottom], [0, 1], top: H, bottom: 0)
        ctx.drawRadialGradient(gradient([t.glow, t.glow.withAlphaComponent(0)], [0, 1]),
                               startCenter: CGPoint(x: W / 2, y: H * 0.42), startRadius: 0,
                               endCenter: CGPoint(x: W / 2, y: H * 0.42), endRadius: 820, options: [])

        drawCentered(text("The notch comes alive.", 88, .bold, t.title, kern: -1.5), cx: W / 2, top: 92, height: H)
        drawCentered(text("Live activities, a timer and your music, in a notch for every Mac.", 33, .regular, t.subtitle),
                     cx: W / 2, top: 208, height: H)

        drawMacBook(ctx, lidTopCenter: CGPoint(x: W / 2, y: H - 312), lidWidth: 1200, finish: t.finish,
                    wallpaper: wallpaper, shadow: t.shadow, island: openIsland)
        drawCentered(text("MacBook Pro 13-inch, 2017", 26, .medium, t.subtitle), cx: W / 2, top: 1228, height: H)
    }
    save(rep, "hero-\(t.name).png")
}

// MARK: - Close-up of the MacBook Pro 2017 (1840 × 760)

let bigWallpaper = makeWallpaper(width: 1675, height: 1047)   // display size at a 1780 px lid
// "web" is plain white, for a white card on the website.
let web = Theme(name: "web", bgTop: rgb(0xFFFFFF), bgBottom: rgb(0xFFFFFF), glow: rgb(0xFFFFFF, 0),
                title: rgb(0x1D1D1F), subtitle: rgb(0x6E6E73), finish: silver, shadow: rgb(0x000000, 0.38))
for t in themes + [web] {
    let rep = render(1840, 760) { ctx, W, H in
        vertical(ctx, [t.bgTop, t.bgBottom], [0, 1], top: H, bottom: 0)
        drawMacBook(ctx, lidTopCenter: CGPoint(x: W / 2, y: H - 60), lidWidth: 1780, finish: t.finish,
                    wallpaper: bigWallpaper, shadow: t.shadow, island: openIsland)
        // Fade out towards the bottom
        ctx.drawLinearGradient(gradient([t.bgBottom.withAlphaComponent(0), t.bgBottom], [0, 1]),
                               start: CGPoint(x: 0, y: 300), end: CGPoint(x: 0, y: 0), options: [])
    }
    save(rep, "macbook-pro-2017-\(t.name).png")
}

// MARK: - Banner (icon + wordmark, transparent)

for (name, color) in [("banner.png", rgb(0x0A1F44)), ("banner-dark.png", rgb(0xEEF4FF))] {
    let word = text("Notch Island", 210, .bold, color, kern: -5)
    let ws = word.size()
    let iconSize: CGFloat = 354
    let rep = render(Int(iconSize + 24 + ws.width + 10), 354) { ctx, W, H in
        drawIcon(ctx, in: CGRect(x: -20, y: 0, width: iconSize, height: iconSize))
        word.draw(at: CGPoint(x: iconSize + 4, y: (H - ws.height) / 2 + 6))
    }
    save(rep, name)
}

// MARK: - Social preview (1280 × 640)

let social = render(1280, 640) { ctx, W, H in
    ctx.drawLinearGradient(gradient([rgb(0x0B1D4A), rgb(0x040814)], [0, 1]),
                           start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [])
    ctx.drawRadialGradient(gradient([rgb(0x2E7CFF, 0.32), rgb(0x2E7CFF, 0)], [0, 1]),
                           startCenter: CGPoint(x: W * 0.85, y: 0), startRadius: 0,
                           endCenter: CGPoint(x: W * 0.85, y: 0), endRadius: 650, options: [])
    // The island hanging from the top edge
    ctx.addPath(notchPath(body: 300, height: 52, bottom: 15, top: 8, topCenter: CGPoint(x: W / 2, y: H + 0.5)))
    ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()

    let word = text("Notch Island", 120, .bold, rgb(0xEEF4FF), kern: -3)
    let ws = word.size()
    let iconSize: CGFloat = 170
    let total = iconSize - 16 + ws.width
    let x0 = W / 2 - total / 2
    drawIcon(ctx, in: CGRect(x: x0 - 14, y: 330, width: iconSize, height: iconSize))
    word.draw(at: CGPoint(x: x0 + iconSize - 16, y: 330 + (iconSize - ws.height) / 2 + 4))

    drawCentered(text("The notch comes alive.", 52, .semibold, rgb(0xDCE7FF)), cx: W / 2, top: 345, height: H)
    drawCentered(text("Notch Island 4  ·  Live activities  ·  Free and open source", 32, .medium, rgb(0x7DB4FF)),
                 cx: W / 2, top: 440, height: H)
}
save(social, "social-preview.png")

// MARK: - The island on a blue wallpaper (website and README)

/// A render from `--render-island`, drawn 3 × as large as on screen.
func island(_ name: String) -> NSImage? {
    args.count > 3 ? NSImage(contentsOfFile: args[3] + "/island-\(name).png") : nil
}

/// A simple menu bar along the top: what the island sits in on a Mac without a notch.
func menuBar(_ ctx: CGContext, W: CGFloat, H: CGFloat, scale: CGFloat) {
    let height = 24 * scale
    ctx.setFillColor(rgb(0xFFFFFF, 0.42).cgColor)
    ctx.fill(CGRect(x: 0, y: H - height, width: W, height: height))
    var x = 20 * scale
    for (i, item) in ["Finder", "File", "Edit", "View"].enumerated() {
        let a = text(item, 13 * scale, i == 0 ? .bold : .regular, rgb(0x1D1D1F))
        a.draw(at: CGPoint(x: x, y: H - height + (height - a.size().height) / 2))
        x += a.size().width + 17 * scale
    }
    let clock = text("Fri 18 Dec  16:40", 13 * scale, .regular, rgb(0x1D1D1F))
    clock.draw(at: CGPoint(x: W - clock.size().width - 20 * scale, y: H - height + (height - clock.size().height) / 2))
}

/// The top of a screen with the island in one of its states.
func screenTop(_ name: String, width: Int, height: Int, islands: [String], gap: CGFloat = 0) -> NSBitmapImageRep? {
    let images = islands.compactMap(island)
    guard images.count == islands.count, !images.isEmpty else { return nil }
    let wallpaper = makeWallpaper(width: width, height: height)
    return render(width, height) { ctx, W, H in
        ctx.draw(wallpaper, in: CGRect(x: 0, y: 0, width: W, height: H))
        menuBar(ctx, W: W, H: H, scale: 3)
        for image in images {
            let s = image.size
            image.draw(in: CGRect(x: (W - s.width) / 2, y: H - s.height, width: s.width, height: s.height))
        }
    }
}

let features: [(String, [String], Int)] = [
    ("v4-player.png", ["expanded"], 1060),
    ("v4-apps.png", ["expanded-apps"], 1260),
    ("v4-compact.png", ["compact"], 520),
    ("v4-charging.png", ["activity-charging"], 520),
    ("v4-low-battery.png", ["activity-low-battery"], 520),
    ("v4-headphones.png", ["activity-headphones"], 560),
    ("v4-volume.png", ["activity-volume"], 520),
    ("v4-timer.png", ["compact-timer"], 520),
    ("v4-timer-open.png", ["expanded-timer"], 1240),
]
for (file, islands, height) in features {
    if let rep = screenTop(file, width: 2600, height: height, islands: islands) { save(rep, file) }
}

// MARK: - Background for screen recordings

// With VIDEO_BG=<file.png>, also draws the empty top of a screen (wallpaper and menu bar) at 2 ×,
// 1920 × 1000 pixels, for recordings of the real island to sit on.
if let path = ProcessInfo.processInfo.environment["VIDEO_BG"] {
    let wallpaper = makeWallpaper(width: 1920, height: 1000)
    let rep = render(1920, 1000) { ctx, W, H in
        ctx.draw(wallpaper, in: CGRect(x: 0, y: 0, width: W, height: H))
        menuBar(ctx, W: W, H: H, scale: 2)
    }
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    print("✓ \(path)")
}
