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
            // A calm night sky with a moon over dark blue hills.
            let sky = CGGradient(colorsSpace: space, colors: [color(0xA9BDFF), color(0x6274DE), color(0x3A3A92), color(0x1F1E56)] as CFArray,
                                 locations: [0, 0.4, 0.72, 1])!
            ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: rect.maxY), end: .zero, options: [])
            // Moon
            ctx.setFillColor(color(0xF2F4FF, 0.96))
            ctx.fillEllipse(in: CGRect(x: 360, y: 380, width: 140, height: 140))
            // Hills
            for (i, hex) in [UInt32(0x3B3A8A), 0x2A2970, 0x1A1948].enumerated() {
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
        player.showDemo(title: "Blue Hour Drive", artist: "Nova Lane", artwork: artwork(),
                        duration: 214, elapsed: 83, app: "com.apple.Music")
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

        // The last one shows the row of apps, with apps that come with every Mac.
        // Then the live activities.
        let renders: [(String, IslandState, [String], LiveActivities.Kind?)] = [
            ("closed", .closed, [], nil), ("compact", .compact, [], nil), ("expanded", .expanded, [], nil),
            ("expanded-apps", .expanded, ["com.apple.Safari", "com.apple.mail", "com.apple.iCal", "com.apple.Notes", "com.apple.Photos"], nil),
            ("activity-charging", .activity, [], .power(percent: 80, charging: true)),
            ("activity-low-battery", .activity, [], .lowBattery(percent: 20)),
            ("activity-headphones", .activity, [], .headphones(name: "AirPods Pro", symbol: "airpodspro")),
            ("activity-volume", .activity, [], .volume(level: 0.62, muted: false)),
            ("activity-timer-done", .activity, [], .timerDone),
            ("compact-timer", .compact, [], nil),
            ("activity-plugged-in", .activity, [], .power(percent: 100, charging: false)),
            ("expanded-timer", .expanded, [], nil),
        ]
        for (name, state, apps, activity) in renders {
            settings.apps = apps
            if let activity { model.activities.show(activity, for: 60) } else { model.activities.dismiss() }
            if name.hasSuffix("-timer") { model.activities.timer.start(seconds: 299) } else { model.activities.timer.stop() }
            let size = model.size(for: state)
            let view = IslandRootView(model: model, fixedState: state)
                .frame(width: size.width + 60 + 2 * model.bubbleRoom, height: size.height + 40)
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
