// Draws the app icon (1024 × 1024 PNG): a colourful wallpaper with a black notch at the top.
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"
let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
let cs = CGColorSpaceCreateDeviceRGB()

func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }
func gradient(_ colors: [CGColor], _ locs: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs)!
}

// Icon shape (macOS grid: 824 px content, ~185 px corners)
let box = CGRect(x: 100, y: 100, width: 824, height: 824)
let squircle = CGPath(roundedRect: box, cornerWidth: 186, cornerHeight: 186, transform: nil)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: c(0, 0, 0, 0.35))
ctx.addPath(squircle); ctx.setFillColor(c(0, 0, 0)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(squircle); ctx.clip()

// Dark background: deep night blue to almost black (blue is the colour of Notch Island 4)
ctx.drawLinearGradient(gradient([c(0.05, 0.12, 0.38), c(0.02, 0.05, 0.16), c(0.01, 0.01, 0.04)], [0, 0.55, 1]),
                       start: CGPoint(x: 100, y: 924), end: CGPoint(x: 924, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

// Glowing blue ribbon
let band = CGMutablePath()
band.move(to: CGPoint(x: 470, y: 80))
band.addCurve(to: CGPoint(x: 950, y: 860), control1: CGPoint(x: 700, y: 260), control2: CGPoint(x: 860, y: 560))
band.addLine(to: CGPoint(x: 950, y: 560))
band.addCurve(to: CGPoint(x: 700, y: 80), control1: CGPoint(x: 900, y: 360), control2: CGPoint(x: 820, y: 180))
band.closeSubpath()
ctx.saveGState()
ctx.addPath(band); ctx.clip()
ctx.drawLinearGradient(gradient([c(0.62, 0.88, 1.0), c(0.22, 0.56, 1.0), c(0.10, 0.25, 0.85), c(0.03, 0.06, 0.30)], [0, 0.25, 0.65, 1]),
                       start: CGPoint(x: 940, y: 600), end: CGPoint(x: 600, y: 300), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
ctx.restoreGState()

// Light sheet at the bottom left
let sheet = CGMutablePath()
sheet.move(to: CGPoint(x: 80, y: 80))
sheet.addLine(to: CGPoint(x: 80, y: 360))
sheet.addCurve(to: CGPoint(x: 700, y: 80), control1: CGPoint(x: 330, y: 470), control2: CGPoint(x: 560, y: 360))
sheet.closeSubpath()
ctx.saveGState()
ctx.addPath(sheet); ctx.clip()
ctx.drawLinearGradient(gradient([c(0.97, 0.96, 0.96), c(0.80, 0.79, 0.80)], [0, 1]),
                       start: CGPoint(x: 200, y: 380), end: CGPoint(x: 500, y: 80), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
ctx.restoreGState()
// Glowing blue edge along the sheet
let edge = CGMutablePath()
edge.move(to: CGPoint(x: 80, y: 360))
edge.addCurve(to: CGPoint(x: 700, y: 80), control1: CGPoint(x: 330, y: 470), control2: CGPoint(x: 560, y: 360))
ctx.addPath(edge)
ctx.setStrokeColor(c(0.30, 0.62, 1.0, 0.9)); ctx.setLineWidth(6); ctx.strokePath()

// The notch, same shape as in the app
let k: CGFloat = 1.5, f: CGFloat = 0.19
let H: CGFloat = 92, body: CGFloat = 330, te: CGFloat = 13 * k, be: CGFloat = 26 * k
let W = body + 2 * te
let ox = 512 - W / 2, oy = 924 - H
let p = CGMutablePath()
func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x, y: oy + y) }
func corner(_ cc: CGPoint, _ d1: CGVector, _ d2: CGVector, _ e: CGFloat) {
    p.addCurve(to: CGPoint(x: cc.x + d2.dx * e, y: cc.y + d2.dy * e),
               control1: CGPoint(x: cc.x - d1.dx * e * f, y: cc.y - d1.dy * e * f),
               control2: CGPoint(x: cc.x + d2.dx * e * f, y: cc.y + d2.dy * e * f))
}
p.move(to: pt(0, H + 20)); p.addLine(to: pt(0, H))
corner(pt(te, H), CGVector(dx: 1, dy: 0), CGVector(dx: 0, dy: -1), te)
p.addLine(to: pt(te, be))
corner(pt(te, 0), CGVector(dx: 0, dy: -1), CGVector(dx: 1, dy: 0), be)
p.addLine(to: pt(W - te - be, 0))
corner(pt(W - te, 0), CGVector(dx: 1, dy: 0), CGVector(dx: 0, dy: 1), be)
p.addLine(to: pt(W - te, H - te))
corner(pt(W - te, H), CGVector(dx: 0, dy: 1), CGVector(dx: 1, dy: 0), te)
p.addLine(to: pt(W, H + 20)); p.closeSubpath()
ctx.addPath(p); ctx.setFillColor(c(0, 0, 0)); ctx.fillPath()

// Camera dot
ctx.setFillColor(c(0.10, 0.11, 0.16))
ctx.fillEllipse(in: CGRect(x: 512 - 11, y: oy + H / 2 - 4, width: 22, height: 22))

ctx.restoreGState()

// Fine outline
ctx.addPath(squircle); ctx.setStrokeColor(c(1, 1, 1, 0.10)); ctx.setLineWidth(2); ctx.strokePath()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
