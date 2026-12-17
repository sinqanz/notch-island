import AppKit
import SwiftUI

/// Made-up music and artwork for screenshots, so no real songs or covers end up in the README.
enum Demo {
    static func artwork() -> NSImage {
        NSImage(size: NSSize(width: 600, height: 600), flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let space = CGColorSpace(name: CGColorSpace.sRGB)!
            func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
                CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                        blue: CGFloat(hex & 0xFF) / 255, alpha: a)
            }
            let sky = CGGradient(colorsSpace: space, colors: [color(0xFFC46B), color(0xFF6F61), color(0xB8336A), color(0x3B1B5A)] as CFArray,
                                 locations: [0, 0.35, 0.7, 1])!
            ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: rect.maxY), end: .zero, options: [])
            // Sun
            ctx.setFillColor(color(0xFFF1C9, 0.95))
            ctx.fillEllipse(in: CGRect(x: 190, y: 230, width: 220, height: 220))
            // Hills
            for (i, hex) in [UInt32(0x7A2A6E), 0x4A1D5E, 0x2A0F3D].enumerated() {
                let y = CGFloat(250 - i * 80)
                let hill = CGMutablePath()
                hill.move(to: CGPoint(x: 0, y: y))
                hill.addCurve(to: CGPoint(x: 600, y: y + 40), control1: CGPoint(x: 180, y: y + 120), control2: CGPoint(x: 380, y: y - 60))
                hill.addLine(to: CGPoint(x: 600, y: 0))
                hill.addLine(to: .zero)
                hill.closeSubpath()
                ctx.addPath(hill)
                ctx.setFillColor(color(hex))
                ctx.fillPath()
            }
            return true
        }
    }

    static func fill(_ player: NowPlaying) {
        player.showDemo(title: "Golden Hour Drive", artist: "Nova Lane", artwork: artwork(),
                        duration: 214, elapsed: 83, app: nil)
    }

    /// Renders the island in each state as PNGs (`NotchIsland --render-island <folder>`).
    @MainActor
    static func render(to folder: URL) {
        let defaults = UserDefaults(suiteName: "NotchIslandRender")!
        defaults.removePersistentDomain(forName: "NotchIslandRender")
        let settings = IslandSettings(defaults: defaults)
        settings.width = 217
        settings.height = 38
        settings.bottomRadius = 11
        settings.topRadius = 6
        let player = NowPlaying(backend: nil)
        fill(player)
        let model = IslandModel(settings: settings, player: player)

        // The last one shows the row of apps (Beta), with apps that come with every Mac.
        let renders: [(String, IslandState, [String])] = [
            ("closed", .closed, []), ("compact", .compact, []), ("expanded", .expanded, []),
            ("expanded-apps", .expanded, ["com.apple.Safari", "com.apple.mail", "com.apple.iCal", "com.apple.Notes", "com.apple.Photos"]),
        ]
        for (name, state, apps) in renders {
            settings.apps = apps
            let size = model.size(for: state)
            let view = IslandRootView(model: model, fixedState: state)
                .frame(width: size.width + 60, height: size.height + 40)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            guard let image = renderer.cgImage else { continue }
            let rep = NSBitmapImageRep(cgImage: image)
            let url = folder.appendingPathComponent("island-\(name).png")
            try? rep.representation(using: .png, properties: [:])?.write(to: url)
            print("✓ \(url.path)")
        }
        defaults.removePersistentDomain(forName: "NotchIslandRender")
    }
}
