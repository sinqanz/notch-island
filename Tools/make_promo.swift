// Draws the README images: banner, hero (light + dark) and the social preview.
//
//   swift Tools/make_promo.swift <out-dir> <icon-1024.png> <settings-light.png> <settings-dark.png> "<new Mac>" "<month>"
//
// For a monthly update, change the last two arguments, e.g. "MacBook Pro 2018" "January".
import AppKit

let args = CommandLine.arguments
guard args.count >= 5 else {
    print("usage: make_promo.swift <out-dir> <icon.png> <settings-light.png> <settings-dark.png> [new Mac] [month]")
    exit(1)
}
let outDir = URL(fileURLWithPath: args[1])
let icon = NSImage(contentsOfFile: args[2])!
let shots = ["light": NSImage(contentsOfFile: args[3])!, "dark": NSImage(contentsOfFile: args[4])!]
let newMac = args.count > 5 ? args[5] : "MacBook Pro 2017"
let month = args.count > 6 ? args[6] : "December"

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

/// Wallpaper in the style of the app icon: aubergine, a glowing orange ribbon and a light sheet.
func drawWallpaper(_ ctx: CGContext, in r: CGRect) {
    ctx.saveGState()
    ctx.clip(to: r)
    ctx.drawLinearGradient(gradient([rgb(0x4D0A33), rgb(0x1A0412), rgb(0x080206)], [0, 0.55, 1]),
                           start: CGPoint(x: r.minX, y: r.maxY), end: CGPoint(x: r.maxX, y: r.minY), options: extend)
    func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }

    let band = CGMutablePath()
    band.move(to: P(0.42, -0.02))
    band.addCurve(to: P(1.02, 0.98), control1: P(0.66, 0.22), control2: P(0.86, 0.58))
    band.addLine(to: P(1.02, 0.62))
    band.addCurve(to: P(0.66, -0.02), control1: P(0.94, 0.38), control2: P(0.82, 0.14))
    band.closeSubpath()
    ctx.saveGState(); ctx.addPath(band); ctx.clip()
    ctx.drawLinearGradient(gradient([rgb(0xFFD27A), rgb(0xFF6A1A), rgb(0xC0141A), rgb(0x3A0414)], [0, 0.25, 0.65, 1]),
                           start: P(1.0, 0.75), end: P(0.6, 0.3), options: extend)
    ctx.restoreGState()

    let sheet = CGMutablePath()
    sheet.move(to: P(-0.02, -0.02)); sheet.addLine(to: P(-0.02, 0.36))
    sheet.addCurve(to: P(0.70, -0.02), control1: P(0.28, 0.52), control2: P(0.55, 0.36))
    sheet.closeSubpath()
    ctx.saveGState(); ctx.addPath(sheet); ctx.clip()
    ctx.drawLinearGradient(gradient([rgb(0xF7F5F5), rgb(0xC9C7C9)], [0, 1]),
                           start: P(0.2, 0.4), end: P(0.5, 0.0), options: extend)
    ctx.restoreGState()
    let edge = CGMutablePath()
    edge.move(to: P(-0.02, 0.36))
    edge.addCurve(to: P(0.70, -0.02), control1: P(0.28, 0.52), control2: P(0.55, 0.36))
    ctx.addPath(edge); ctx.setStrokeColor(rgb(0xFF5A26, 0.9).cgColor); ctx.setLineWidth(3); ctx.strokePath()
    ctx.restoreGState()
}

/// A laptop seen from the front, with the island at the top of its screen.
/// Everything on the screen is drawn true to scale for a 1680 × 1050 pt display (MacBook Pro 13", 2017).
func drawLaptop(_ ctx: CGContext, lid: CGRect, window: NSImage? = nil) {
    // Floor shadow
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 60, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    ctx.setFillColor(NSColor.black.withAlphaComponent(0.5).cgColor)
    ctx.fillEllipse(in: CGRect(x: lid.minX + 40, y: lid.minY - 40, width: lid.width - 80, height: 24))
    ctx.restoreGState()

    // Lid: aluminium rim + black glass
    let outer = CGPath(roundedRect: lid, cornerWidth: 30, cornerHeight: 30, transform: nil)
    ctx.addPath(outer); ctx.setFillColor(rgb(0xA6A6AC).cgColor); ctx.fillPath()
    let glass = lid.insetBy(dx: 3, dy: 3)
    ctx.addPath(CGPath(roundedRect: glass, cornerWidth: 27, cornerHeight: 27, transform: nil))
    ctx.setFillColor(rgb(0x0B0B0D).cgColor); ctx.fillPath()

    let screen = CGRect(x: glass.minX + 22, y: glass.minY + 42, width: glass.width - 44, height: glass.height - 64)
    drawWallpaper(ctx, in: screen)
    let ui = screen.width / 1680

    // Menu bar
    let mbH = 24 * ui
    let mb = CGRect(x: screen.minX, y: screen.maxY - mbH, width: screen.width, height: mbH)
    // The settings window, open on the desktop (screenshot has ~56 pt shadow left/right, ~37 pt on top)
    if let window {
        let s = ui
        let w = window.size.width * s, h = window.size.height * s
        let r = CGRect(x: screen.maxX - 48 * s - w + 56 * s, y: screen.maxY - mbH - 18 * s + 37 * s - h, width: w, height: h)
        ctx.saveGState(); ctx.clip(to: screen)
        window.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1)
        ctx.restoreGState()
    }

    ctx.setFillColor(NSColor.white.withAlphaComponent(0.16).cgColor); ctx.fill(mb)
    var x = mb.minX + 16 * ui
    let baseY = mb.midY - 8 * ui
    for (i, item) in ["Notch Island", "File", "Edit", "View", "Window", "Help"].enumerated() {
        let a = text(item, 14 * ui, i == 0 ? .bold : .medium, NSColor.white.withAlphaComponent(0.92))
        a.draw(at: CGPoint(x: x, y: baseY))
        x += a.size().width + 18 * ui
    }
    let clock = text("Fri 11 Dec  18:58", 14 * ui, .medium, NSColor.white.withAlphaComponent(0.92))
    let cx = mb.maxX - 16 * ui - clock.size().width
    clock.draw(at: CGPoint(x: cx, y: baseY))
    // Battery
    let bat = CGRect(x: cx - 46 * ui, y: mb.midY - 5.5 * ui, width: 24 * ui, height: 11 * ui)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor); ctx.setLineWidth(1.4 * ui)
    ctx.addPath(CGPath(roundedRect: bat, cornerWidth: 3 * ui, cornerHeight: 3 * ui, transform: nil)); ctx.strokePath()
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.9).cgColor)
    ctx.fill(bat.insetBy(dx: 2.5 * ui, dy: 2.5 * ui).divided(atDistance: 14 * ui, from: .minXEdge).slice)
    ctx.fill(CGRect(x: bat.maxX + 1 * ui, y: bat.midY - 2 * ui, width: 2 * ui, height: 4 * ui))
    // Notch Island menu bar icon
    let ic = CGRect(x: bat.minX - 36 * ui, y: mb.midY - 7 * ui, width: 20 * ui, height: 14 * ui)
    ctx.addPath(CGPath(roundedRect: ic.insetBy(dx: 1.5 * ui, dy: 1.5 * ui), cornerWidth: 2.5 * ui, cornerHeight: 2.5 * ui, transform: nil))
    ctx.strokePath()
    ctx.addPath(notchPath(body: 7 * ui, height: 4.2 * ui, bottom: 1.2 * ui, top: 0.8 * ui,
                          topCenter: CGPoint(x: ic.midX, y: ic.maxY - 1.5 * ui)))
    ctx.fillPath()

    // The island
    ctx.addPath(notchPath(body: 217 * ui, height: 38 * ui, bottom: 11 * ui, top: 6 * ui,
                          topCenter: CGPoint(x: screen.midX, y: screen.maxY + 0.5)))
    ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()

    // Base with the thumb cut-out
    let base = CGRect(x: lid.minX - 60, y: lid.minY - 26, width: lid.width + 120, height: 26)
    let basePath = CGMutablePath()
    basePath.move(to: CGPoint(x: base.minX, y: base.maxY))
    basePath.addLine(to: CGPoint(x: base.maxX, y: base.maxY))
    basePath.addCurve(to: CGPoint(x: base.maxX - 40, y: base.minY),
                      control1: CGPoint(x: base.maxX, y: base.minY + 6), control2: CGPoint(x: base.maxX - 10, y: base.minY))
    basePath.addLine(to: CGPoint(x: base.minX + 40, y: base.minY))
    basePath.addCurve(to: CGPoint(x: base.minX, y: base.maxY),
                      control1: CGPoint(x: base.minX + 10, y: base.minY), control2: CGPoint(x: base.minX, y: base.minY + 6))
    basePath.closeSubpath()
    ctx.saveGState(); ctx.addPath(basePath); ctx.clip()
    ctx.drawLinearGradient(gradient([rgb(0xF0F0F3), rgb(0xC4C4CA), rgb(0x8E8E95)], [0, 0.45, 1]),
                           start: CGPoint(x: 0, y: base.maxY), end: CGPoint(x: 0, y: base.minY), options: extend)
    let thumb = CGRect(x: base.midX - 90, y: base.maxY - 9, width: 180, height: 14)
    ctx.addPath(CGPath(roundedRect: thumb, cornerWidth: 7, cornerHeight: 7, transform: nil))
    ctx.setFillColor(rgb(0x9C9CA3).cgColor); ctx.fillPath()
    ctx.restoreGState()
    ctx.setFillColor(rgb(0x3A3A3F).cgColor)
    ctx.fill(CGRect(x: lid.minX + 20, y: base.maxY - 2, width: lid.width - 40, height: 2))
}

func drawIcon(_ ctx: CGContext, in r: CGRect) {
    icon.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1)
}

// MARK: - Palette

struct Theme {
    let name: String
    let bgTop: NSColor, bgBottom: NSColor, glow: NSColor
    let title: NSColor, subtitle: NSColor
    let pillFill: NSColor, pillText: NSColor
}
let themes = [
    Theme(name: "light", bgTop: rgb(0xFCF7F4), bgBottom: rgb(0xF2E4EA), glow: rgb(0xFFD9C2, 0.9),
          title: rgb(0x2A0B20), subtitle: rgb(0x6E5866),
          pillFill: rgb(0xFF6A2B, 0.14), pillText: rgb(0xB43A0E)),
    Theme(name: "dark", bgTop: rgb(0x22091B), bgBottom: rgb(0x0A0408), glow: rgb(0x5A1238, 0.9),
          title: rgb(0xF7EEF1), subtitle: rgb(0xBFA9B6),
          pillFill: rgb(0xFF6A2B, 0.20), pillText: rgb(0xFFA06E)),
]

// MARK: - Hero (1840 × 1460)

for t in themes {
    let rep = render(1840, 1460) { ctx, W, H in
        ctx.drawLinearGradient(gradient([t.bgTop, t.bgBottom], [0, 1]),
                               start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0), options: [])
        ctx.drawRadialGradient(gradient([t.glow, t.glow.withAlphaComponent(0)], [0, 1]),
                               startCenter: CGPoint(x: W / 2, y: H - 60), startRadius: 0,
                               endCenter: CGPoint(x: W / 2, y: H - 60), endRadius: 900, options: [])

        // "New" pill
        let pill = text("NEW IN \(month.uppercased())  ·  \(newMac)", 24, .semibold, t.pillText, kern: 1.2)
        let ps = pill.size()
        let pr = CGRect(x: W / 2 - ps.width / 2 - 24, y: H - 72 - 50, width: ps.width + 48, height: 50)
        ctx.addPath(CGPath(roundedRect: pr, cornerWidth: 25, cornerHeight: 25, transform: nil))
        ctx.setFillColor(t.pillFill.cgColor); ctx.fillPath()
        pill.draw(at: CGPoint(x: pr.midX - ps.width / 2, y: pr.midY - ps.height / 2))

        drawCentered(text("The notch, on every Mac.", 92, .bold, t.title, kern: -2), cx: W / 2, top: 140, height: H)
        drawCentered(text("A Dynamic Island-style notch for Macs that don’t have one. Free and open source.", 34, .regular, t.subtitle),
                     cx: W / 2, top: 262, height: H)

        let lidW: CGFloat = 1600, lidH: CGFloat = 1010
        let lid = CGRect(x: W / 2 - lidW / 2, y: H - 350 - lidH, width: lidW, height: lidH)
        drawLaptop(ctx, lid: lid, window: shots[t.name]!)
    }
    save(rep, "hero-\(t.name).png")
}

// MARK: - Banner (icon + wordmark, transparent)

for (name, color) in [("banner.png", rgb(0x2A0B20)), ("banner-dark.png", rgb(0xF7EEF1))] {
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
    ctx.drawLinearGradient(gradient([rgb(0x2A0B22), rgb(0x0C0409)], [0, 1]),
                           start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [])
    ctx.drawRadialGradient(gradient([rgb(0xFF6A2B, 0.22), rgb(0xFF6A2B, 0)], [0, 1]),
                           startCenter: CGPoint(x: W * 0.85, y: 0), startRadius: 0,
                           endCenter: CGPoint(x: W * 0.85, y: 0), endRadius: 650, options: [])
    // The island hanging from the top edge
    ctx.addPath(notchPath(body: 300, height: 52, bottom: 15, top: 8, topCenter: CGPoint(x: W / 2, y: H + 0.5)))
    ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()

    let word = text("Notch Island", 120, .bold, rgb(0xF7EEF1), kern: -3)
    let ws = word.size()
    let iconSize: CGFloat = 170
    let total = iconSize - 16 + ws.width
    let x0 = W / 2 - total / 2
    drawIcon(ctx, in: CGRect(x: x0 - 14, y: 330, width: iconSize, height: iconSize))
    word.draw(at: CGPoint(x: x0 + iconSize - 16, y: 330 + (iconSize - ws.height) / 2 + 4))

    drawCentered(text("The notch, on every Mac.", 52, .semibold, rgb(0xEBDDE3)), cx: W / 2, top: 345, height: H)
    drawCentered(text("Free and open source  ·  macOS 13+  ·  New: \(newMac)", 32, .medium, rgb(0xFF9A63)),
                 cx: W / 2, top: 440, height: H)
}
save(social, "social-preview.png")
