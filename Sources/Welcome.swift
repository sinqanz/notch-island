import AppKit
import ServiceManagement
import SwiftUI

// MARK: - The handwritten hello

/// Our own handwritten "hello": one continuous stroke, leaning right like handwriting.
struct HelloShape: Shape {
    private typealias Curve = (to: CGPoint, c1: CGPoint, c2: CGPoint)

    private static let start = CGPoint(x: 18, y: 180)
    /// Drawn in a 520 × 230 box with the baseline at 188, before leaning.
    private static let curves: [Curve] = [
        // h
        (CGPoint(x: 100, y: 70), CGPoint(x: 52, y: 172), CGPoint(x: 86, y: 122)),
        (CGPoint(x: 126, y: 52), CGPoint(x: 108, y: 38), CGPoint(x: 134, y: 26)),
        (CGPoint(x: 88, y: 190), CGPoint(x: 120, y: 82), CGPoint(x: 100, y: 140)),
        (CGPoint(x: 132, y: 132), CGPoint(x: 98, y: 160), CGPoint(x: 112, y: 132)),
        (CGPoint(x: 150, y: 176), CGPoint(x: 152, y: 132), CGPoint(x: 150, y: 160)),
        (CGPoint(x: 174, y: 184), CGPoint(x: 150, y: 190), CGPoint(x: 164, y: 192)),
        // e
        (CGPoint(x: 212, y: 146), CGPoint(x: 192, y: 176), CGPoint(x: 214, y: 160)),
        (CGPoint(x: 182, y: 156), CGPoint(x: 210, y: 128), CGPoint(x: 184, y: 132)),
        (CGPoint(x: 232, y: 182), CGPoint(x: 180, y: 182), CGPoint(x: 204, y: 196)),
        // l
        (CGPoint(x: 282, y: 70), CGPoint(x: 256, y: 168), CGPoint(x: 280, y: 110)),
        (CGPoint(x: 258, y: 76), CGPoint(x: 286, y: 34), CGPoint(x: 256, y: 36)),
        (CGPoint(x: 274, y: 186), CGPoint(x: 260, y: 122), CGPoint(x: 262, y: 172)),
        (CGPoint(x: 308, y: 180), CGPoint(x: 282, y: 196), CGPoint(x: 298, y: 190)),
        // l
        (CGPoint(x: 356, y: 70), CGPoint(x: 332, y: 166), CGPoint(x: 354, y: 110)),
        (CGPoint(x: 332, y: 76), CGPoint(x: 360, y: 34), CGPoint(x: 330, y: 36)),
        (CGPoint(x: 348, y: 186), CGPoint(x: 334, y: 122), CGPoint(x: 336, y: 172)),
        (CGPoint(x: 384, y: 172), CGPoint(x: 356, y: 196), CGPoint(x: 372, y: 190)),
        // o
        (CGPoint(x: 424, y: 136), CGPoint(x: 392, y: 156), CGPoint(x: 404, y: 136)),
        (CGPoint(x: 432, y: 188), CGPoint(x: 452, y: 136), CGPoint(x: 456, y: 178)),
        (CGPoint(x: 406, y: 150), CGPoint(x: 408, y: 198), CGPoint(x: 394, y: 168)),
        (CGPoint(x: 456, y: 142), CGPoint(x: 416, y: 136), CGPoint(x: 438, y: 136)),
        // the flourish at the end
        (CGPoint(x: 504, y: 128), CGPoint(x: 474, y: 146), CGPoint(x: 492, y: 140)),
    ]

    /// The higher a point, the further right, so the letters lean like handwriting.
    private static func lean(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + (188 - p.y) * 0.24 - 10, y: p.y) }

    private static let designPath: Path = {
        var p = Path()
        p.move(to: lean(start))
        for c in curves { p.addCurve(to: lean(c.to), control1: lean(c.c1), control2: lean(c.c2)) }
        return p
    }()

    func path(in rect: CGRect) -> Path {
        let box = Self.designPath.boundingRect
        let scale = min(rect.width / box.width, rect.height / box.height)
        let x = rect.midX - box.midX * scale, y = rect.midY - box.midY * scale
        return Self.designPath.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: x, ty: y))
    }

    // MARK: A hand's pace

    /// How long writing the word takes.
    static let duration = 4.15

    /// Where each part of the word ends (counted in curves) and when it's done, in seconds.
    /// The pen speeds up and slows down within each part, a little slower in the loops.
    private static let parts: [(endCurve: Int, endTime: Double)] = [(6, 1.25), (9, 1.85), (13, 2.5), (17, 3.15), (21, 3.85), (22, duration)]

    /// How much of the stroke is written after `time` seconds, from 0 to 1.
    static func progress(at time: Double) -> Double {
        var done = 0.0, doneTime = 0.0
        for part in parts {
            let end = partEnds[part.endCurve - 1]
            if time <= part.endTime {
                let x = max(0, min(1, (time - doneTime) / (part.endTime - doneTime)))
                return done + (end - done) * (0.5 - 0.5 * cos(.pi * x))
            }
            done = end
            doneTime = part.endTime
        }
        return 1
    }

    /// For each curve, how far along the whole stroke it ends (0…1), measured by walking along the curves.
    private static let partEnds: [Double] = {
        var from = lean(start), lengths: [Double] = []
        for c in curves {
            let a = from, b = lean(c.c1), cc = lean(c.c2), d = lean(c.to)
            var length = 0.0, previous = a
            for i in 1...120 {
                let t = CGFloat(i) / 120, u: CGFloat = 1 - t
                let w0: CGFloat = u * u * u, w1: CGFloat = 3 * u * u * t, w2: CGFloat = 3 * u * t * t, w3: CGFloat = t * t * t
                let x: CGFloat = w0 * a.x + w1 * b.x + w2 * cc.x + w3 * d.x
                let y: CGFloat = w0 * a.y + w1 * b.y + w2 * cc.y + w3 * d.y
                length += hypot(Double(x - previous.x), Double(y - previous.y))
                previous = CGPoint(x: x, y: y)
            }
            lengths.append(length)
            from = d
        }
        let total = lengths.reduce(0, +)
        var sum = 0.0
        return lengths.map { sum += $0; return sum / total }
    }()
}

/// "hello" writes itself, then greets you in other languages, and starts over.
private struct HelloGreeting: View {
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let greetings = ["hallo", "bonjour", "hola", "ciao", "olá", "hej", "こんにちは", "안녕하세요", "привет"]
    private static let hold = 1.6, each = 1.5
    private static var cycle: Double { HelloShape.duration + hold + Double(greetings.count) * each }

    var body: some View {
        if reduceMotion {
            hello(progress: 1)
        } else {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSince(start).truncatingRemainder(dividingBy: Self.cycle)
                let helloEnds = HelloShape.duration + Self.hold
                ZStack {
                    if t < helloEnds {
                        hello(progress: HelloShape.progress(at: t))
                            .opacity(t > helloEnds - 0.35 ? (helloEnds - t) / 0.35 : 1)
                    } else {
                        let g = t - helloEnds
                        let i = min(Int(g / Self.each), Self.greetings.count - 1)
                        let local = g - Double(i) * Self.each
                        Text(Self.greetings[i])
                            .font(.system(size: 72, weight: .light))
                            .foregroundColor(.white)
                            .opacity(min(local / 0.35, (Self.each - local) / 0.35, 1))
                            .scaleEffect(0.97 + 0.03 * min(local / 0.35, 1))
                    }
                }
            }
        }
    }

    private func hello(progress: Double) -> some View {
        HelloShape()
            .trim(from: 0, to: progress)
            .stroke(Color.white, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            .frame(width: 440, height: 180)
            .accessibilityLabel("hello")
    }
}

// MARK: - The setup window

enum WelcomePage: Int, CaseIterable {
    case hello, welcome, notch, musicAndApps, done
}

struct WelcomeView: View {
    @ObservedObject var settings: IslandSettings
    @State var page: WelcomePage
    let finish: () -> Void

    var body: some View {
        ZStack {
            // A dark backdrop with a soft light from the top, like the island's glow.
            // It reaches up under the title bar, so the window is one dark surface.
            Color(red: 0.035, green: 0.035, blue: 0.045).ignoresSafeArea()
            RadialGradient(colors: [Color(red: 0.32, green: 0.36, blue: 0.62).opacity(0.35), .clear],
                           center: .top, startRadius: 0, endRadius: 520)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Group {
                    switch page {
                    case .hello: HelloPage(next: { go(.welcome) })
                    case .welcome: WelcomePageView()
                    case .notch: NotchPage(settings: settings)
                    case .musicAndApps: MusicAndAppsPage(settings: settings)
                    case .done: DonePage()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(x: 24)), removal: .opacity.combined(with: .offset(x: -24))))
                .id(page)

                if page != .hello {
                    bottomBar
                }
            }
        }
        .frame(width: 760, height: 540)
        .preferredColorScheme(.dark)
    }

    private var bottomBar: some View {
        HStack {
            Button("Back") { go(WelcomePage(rawValue: page.rawValue - 1) ?? .hello) }
                .buttonStyle(QuietButtonStyle())
                .focusable(false)
                .keyboardShortcut(.leftArrow, modifiers: [])
            Spacer()
            PageDots(count: WelcomePage.allCases.count - 1, current: page.rawValue - 1)
            Spacer()
            if page == .done {
                Button("Start Using Notch Island", action: finish)
                    .buttonStyle(PrimaryButtonStyle())
                    .focusable(false)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Continue") { go(WelcomePage(rawValue: page.rawValue + 1) ?? .done) }
                    .buttonStyle(PrimaryButtonStyle())
                    .focusable(false)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 32)
        .padding(.bottom, 28)
    }

    private func go(_ next: WelcomePage) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { page = next }
    }
}

private struct HelloPage: View {
    let next: () -> Void
    @State private var showButton = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            HelloGreeting().frame(height: 200)
            Spacer()
            Button("Get Started", action: next)
                .buttonStyle(PrimaryButtonStyle(wide: true))
                .focusable(false)
                .keyboardShortcut(.defaultAction)
                .opacity(showButton ? 1 : 0)
                .padding(.bottom, 44)
        }
        .onAppear {
            // The button fades in once the word is written, so the hello gets the stage first.
            DispatchQueue.main.asyncAfter(deadline: .now() + HelloShape.duration) {
                withAnimation(.easeOut(duration: 0.6)) { showButton = true }
            }
        }
    }
}

private struct WelcomePageView: View {
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
            PageTitle(title: "Welcome to Notch Island",
                      text: "A notch for your Mac, with your music and your favourite apps one hover away. Setting it up takes less than a minute.")
                .padding(.top, 18)
            VStack(alignment: .leading, spacing: 16) {
                Feature(symbol: "music.note", title: "Your music, one hover away", text: "Point at the island to see what's playing and control it.")
                Feature(symbol: "square.grid.2x2", title: "Your apps, right there", text: "Drag apps onto the island and open them with one click.")
                Feature(symbol: "keyboard", title: "One shortcut away", text: "Control-Option-N opens the island from any app.")
            }
            .frame(width: 420)
            .padding(.top, 28)
            Spacer()
        }
    }
}

private struct NotchPage: View {
    @ObservedObject var settings: IslandSettings
    @State private var chosen: IslandPreset?

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            PageTitle(title: "Choose your notch",
                      text: "Look at the top of your screen: the island changes as you choose. You can fine-tune it in the settings later.")
            HStack(spacing: 14) {
                ForEach(IslandPreset.allCases) { preset in
                    PresetCard(preset: preset, selected: chosen == preset) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { chosen = preset }
                        settings.apply(preset)
                        settings.isVisible = true
                    }
                }
            }
            .padding(.top, 34)
            Spacer()
        }
        .onAppear { chosen = chosen ?? settings.matchingPreset }
    }
}

private struct PresetCard: View {
    let preset: IslandPreset
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 14) {
                // The top of a screen with this preset's notch, drawn larger than life so the sizes are easy to tell apart.
                let v = preset.values(base: CGSize(width: 10, height: 10))
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.08))
                    NotchMini(width: 30 + v.width * 2.2, height: 8 + v.height * 0.8)
                }
                .frame(width: 128, height: 72)
                Text(preset.title).font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(selected ? 0.12 : (hovering ? 0.08 : 0.05))))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(selected ? 0.85 : 0.1), lineWidth: selected ? 2 : 1))
            .scaleEffect(hovering ? 1.02 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.75), value: hovering)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { hovering = $0 }
        .accessibilityLabel(preset.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct NotchMini: View {
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        UnevenNotch().fill(Color.black).frame(width: width, height: height)
    }
}

/// A small notch: flat on top, round at the bottom corners.
private struct UnevenNotch: Shape {
    func path(in r: CGRect) -> Path {
        let radius = min(r.height * 0.45, 8)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - radius))
        p.addQuadCurve(to: CGPoint(x: r.maxX - radius, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - radius), control: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

private struct MusicAndAppsPage: View {
    @ObservedObject var settings: IslandSettings

    var body: some View {
        let apps = settings.apps.compactMap(IslandApp.init(id:))
        VStack(spacing: 0) {
            Spacer()
            PageTitle(title: "Music and apps",
                      text: "While Music, Spotify or your browser plays, the island shows the song. Point at it for the full player.")
            VStack(spacing: 16) {
                HStack(spacing: 10) {
                    ForEach(apps) { app in
                        Image(nsImage: app.icon).resizable().interpolation(.high).frame(width: 44, height: 44).help(app.name)
                    }
                    if apps.isEmpty {
                        Text("Drag apps from the Dock or Finder onto the island, or add some now.")
                            .font(.system(size: 13)).foregroundColor(.white.opacity(0.6))
                    }
                }
                .frame(height: 48)
                Button("Add Apps…") { AppPicker.choose { settings.addApps($0) } }
                    .buttonStyle(SecondaryButtonStyle())
                    .focusable(false)
                    .disabled(settings.apps.count >= IslandSettings.maxApps)
            }
            .padding(24)
            .frame(width: 460)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
            .padding(.top, 30)
            Spacer()
        }
    }
}

private struct DonePage: View {
    @State private var loginEnabled = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 54, weight: .regular))
                .foregroundStyle(.white, Color.white.opacity(0.15))
            PageTitle(title: "You're all set", text: "Notch Island lives in the menu bar under the notch icon, where you'll find the settings.")
                .padding(.top, 16)
            VStack(alignment: .leading, spacing: 16) {
                Feature(symbol: "cursorarrow", title: "Point at the island", text: "It opens, and closes again when you move away.")
                Feature(symbol: "keyboard", title: "Control-Option-N", text: "Opens and closes the island from anywhere.")
                Toggle(isOn: Binding(get: { loginEnabled }, set: setLogin)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Open at Login").font(.system(size: 14, weight: .semibold))
                        Text("Start Notch Island when you log in.").font(.system(size: 12)).foregroundColor(.white.opacity(0.6))
                    }
                }
                .toggleStyle(.switch)
                .focusable(false)
                .padding(.leading, 46)
            }
            .frame(width: 420)
            .padding(.top, 26)
            Spacer()
        }
    }

    private func setLogin(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch {}
        loginEnabled = SMAppService.mainApp.status == .enabled
    }
}

// MARK: - Pieces

private struct PageTitle: View {
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 10) {
            Text(title).font(.system(size: 30, weight: .semibold)).foregroundColor(.white)
            Text(text)
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.65))
                .multilineTextAlignment(.center)
                .frame(width: 480)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct Feature: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(0.1)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                Text(text).font(.system(size: 13)).foregroundColor(.white.opacity(0.6)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(Color.white.opacity(i == current ? 0.9 : 0.25))
                    .frame(width: i == current ? 18 : 7, height: 7)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: current)
        .accessibilityElement()
        .accessibilityLabel("Step \(current + 1) of \(count)")
    }
}

/// A white pill with dark text, the main button on every page.
private struct PrimaryButtonStyle: ButtonStyle {
    var wide = false
    func makeBody(configuration: Configuration) -> some View {
        PressableLabel(configuration: configuration) { hovering in
            configuration.label
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.black)
                .padding(.horizontal, wide ? 34 : 22)
                .frame(height: 36)
                .background(Capsule().fill(Color.white.opacity(hovering ? 1 : 0.92)))
        }
    }
}

/// A quiet, translucent pill for things you can also do later.
private struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableLabel(configuration: configuration) { hovering in
            configuration.label
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 18)
                .frame(height: 32)
                .background(Capsule().fill(Color.white.opacity(hovering ? 0.18 : 0.12)))
        }
    }
}

/// Plain text, for Back.
private struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableLabel(configuration: configuration) { hovering in
            configuration.label
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white.opacity(hovering ? 0.95 : 0.6))
                .padding(.horizontal, 10)
                .frame(height: 36)
        }
    }
}

/// Shrinks a little while pressed, brightens on hover, and dims when disabled.
private struct PressableLabel<Label: View>: View {
    let configuration: ButtonStyle.Configuration
    @ViewBuilder let label: (Bool) -> Label
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label(hovering && isEnabled)
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: hovering)
            .onHover { hovering = $0 }
    }
}
