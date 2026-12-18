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
    case hello, welcome, notch, liveActivities, musicAndApps, done
}

/// The setup, laid out like the Mac's own setup assistant: a symbol, a title and a few words on top,
/// one thing to choose in the middle, and Back and Continue at the bottom right.
/// It follows the Mac's light or dark appearance; only the hello stays on black.
struct WelcomeView: View {
    @ObservedObject var settings: IslandSettings
    @State var page: WelcomePage
    let finish: () -> Void

    static let size = CGSize(width: 800, height: 600)

    @State private var forward = true
    @State private var helloWritten = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor).ignoresSafeArea()
            if page == .hello {
                Color.black.ignoresSafeArea().transition(.opacity)
            }

            VStack(spacing: 0) {
                ZStack {
                    Group {
                        switch page {
                        case .hello: HelloPage()
                        case .welcome: WelcomePageView()
                        case .notch: NotchPage(settings: settings)
                        case .liveActivities: LiveActivitiesPage(settings: settings)
                        case .musicAndApps: MusicAndAppsPage(settings: settings)
                        case .done: DonePage()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(pageTransition)
                    .id(page)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { if page == .hello && helloWritten { next() } }

                bottomBar
                    .environment(\.colorScheme, page == .hello ? .dark : colorScheme)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .onAppear {
            // Continue shows once the word is written, so the hello gets the stage first.
            let wait = page == .hello && !reduceMotion ? HelloShape.duration : 0
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
                withAnimation(.easeOut(duration: 0.6)) { helloWritten = true }
            }
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider().opacity(page == .hello ? 0 : 1)
            HStack(spacing: 12) {
                Spacer()
                if page != .hello {
                    Button { go(WelcomePage(rawValue: page.rawValue - 1) ?? .hello) } label: {
                        Text("Back").frame(minWidth: 52)
                    }
                    .focusable(false)
                }
                Button(action: next) {
                    Text(page == .done ? "Start Using Notch Island" : "Continue").frame(minWidth: 52)
                }
                .focusable(false)
                .opacity(page != .hello || helloWritten ? 1 : 0)
            }
            .controlSize(.large)
            .padding(.horizontal, 22)
            .frame(height: 62)
        }
        // Return continues, as in the setup assistant, without turning Continue into a blue button.
        .background(
            Button("", action: next)
                .keyboardShortcut(.defaultAction)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        )
    }

    private var pageTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let dx: CGFloat = 40
        return .asymmetric(insertion: .opacity.combined(with: .offset(x: forward ? dx : -dx)),
                           removal: .opacity.combined(with: .offset(x: forward ? -dx : dx)))
    }

    private func next() {
        if page == .done { finish() } else if page != .hello || helloWritten { go(WelcomePage(rawValue: page.rawValue + 1) ?? .done) }
    }

    private func go(_ target: WelcomePage) {
        guard target != page else { return }
        forward = target.rawValue > page.rawValue
        withAnimation(.easeInOut(duration: 0.4)) { page = target }
    }
}

private struct HelloPage: View {
    var body: some View {
        HelloGreeting()
            .frame(height: 200)
            .offset(y: 17) // centred in the whole window, not just above the bar
    }
}

private struct WelcomePageView: View {
    var body: some View {
        SetupPage(image: NSApp.applicationIconImage,
                  title: "Welcome to Notch Island",
                  text: "A notch at the top of your screen that comes alive when something happens. It shows your music, live activities and your favorite apps. Setting it up takes about a minute.") {
            HStack(spacing: 12) {
                InfoCard(symbol: "music.note", title: "Music", text: "See and control what's playing.")
                InfoCard(symbol: "battery.100.bolt", title: "Live Activities", text: "Charging, headphones, volume and timers.")
                InfoCard(symbol: "square.grid.2x2", title: "Apps", text: "Your favorite apps, one click away.")
            }
        }
    }
}

private struct NotchPage: View {
    @ObservedObject var settings: IslandSettings
    @State private var chosen: IslandPreset?

    var body: some View {
        SetupPage(symbol: "laptopcomputer",
                  title: "Choose Your Notch",
                  text: "Look at the top of your screen: the island changes as you choose. You can fine-tune its size in Settings at any time.") {
            HStack(spacing: 12) {
                ForEach(IslandPreset.allCases) { preset in
                    PresetCard(preset: preset, selected: chosen == preset) {
                        chosen = preset
                        settings.apply(preset)
                        settings.isVisible = true
                    }
                }
            }
        }
        .onAppear { chosen = chosen ?? settings.matchingPreset }
    }
}

private struct LiveActivitiesPage: View {
    @ObservedObject var settings: IslandSettings

    var body: some View {
        SetupPage(symbol: "bell.badge",
                  title: "Live Activities",
                  text: "When something happens on your Mac, the island shows it for a moment and then gets out of the way. You can change these at any time in Settings.") {
            VStack(alignment: .leading, spacing: 14) {
                Text("What should the island show?")
                    .font(.system(size: 13))
                    .padding(.bottom, 2)
                Choice(title: "Battery and Charging", text: "When you plug in, and when the battery runs low.", isOn: $settings.batteryActivity)
                Choice(title: "Headphones", text: "When headphones or speakers connect.", isOn: $settings.headphonesActivity)
                Choice(title: "Volume", text: "A slim bar when you change the volume.", isOn: $settings.volumeActivity)
                Choice(title: "Timer", text: "Start a timer from the island or the menu bar.", isOn: $settings.timerActivity)
            }
            .frame(width: 380, alignment: .leading)
        }
    }
}

private struct MusicAndAppsPage: View {
    @ObservedObject var settings: IslandSettings

    var body: some View {
        let apps = settings.apps.compactMap(IslandApp.init(id:))
        SetupPage(symbol: "square.grid.2x2",
                  title: "Music and Apps",
                  text: "While Music, Spotify or your browser plays, the island shows the song. Below the player it keeps a few apps ready to open. Drag apps onto the island, or add them here.") {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    ForEach(apps) { app in
                        Image(nsImage: app.icon).resizable().interpolation(.high).frame(width: 44, height: 44).help(app.name)
                    }
                    if apps.isEmpty {
                        Text("No apps yet").font(.system(size: 13)).foregroundColor(.secondary)
                    }
                }
                .frame(width: 440, height: 76)
                .background(Card())
                Button("Add Apps…") { AppPicker.choose { settings.addApps($0) } }
                    .focusable(false)
                    .disabled(settings.apps.count >= IslandSettings.maxApps)
            }
        }
    }
}

private struct DonePage: View {
    @State private var loginEnabled = SMAppService.mainApp.status == .enabled

    var body: some View {
        SetupPage(symbol: "checkmark.circle",
                  title: "You're All Set",
                  text: "Point at the island to open it, or press Control-Option-N in any app. Notch Island lives in the menu bar, where you'll also find its settings.") {
            Toggle("Open Notch Island when you log in", isOn: Binding(get: { loginEnabled }, set: setLogin))
                .toggleStyle(.checkbox)
                .focusable(false)
        }
    }

    private func setLogin(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch {}
        loginEnabled = SMAppService.mainApp.status == .enabled
    }
}

// MARK: - Pieces

/// One page of the setup: a blue symbol (or the app's icon), a bold title, a few centred words, and what to choose.
private struct SetupPage<Content: View>: View {
    var symbol: String? = nil
    var image: NSImage? = nil
    let title: String
    let text: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let image {
                    Image(nsImage: image).resizable().interpolation(.high).frame(width: 88, height: 88)
                } else if let symbol {
                    Image(systemName: symbol).font(.system(size: 58)).foregroundColor(.blue)
                }
            }
            .frame(height: 88)
            .padding(.top, 54)
            .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 26, weight: .bold))
                .padding(.top, 20)
            Text(text)
                .font(.system(size: 13))
                .lineSpacing(2)
                .multilineTextAlignment(.center)
                .frame(width: 560)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            content
                .padding(.top, 34)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
}

/// A plain card: white in light mode, a little lighter than the window in dark mode.
private struct Card: View {
    var selected = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        shape
            .fill(Color(nsColor: Self.fill))
            .shadow(color: .black.opacity(0.1), radius: 1.5, y: 0.5)
            .overlay(shape.strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.06), lineWidth: selected ? 3 : 1))
    }

    static let fill = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 1, alpha: 0.08) : .white
    }
}

private struct InfoCard: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .light))
                .foregroundColor(.secondary)
                .frame(height: 34)
            Text(title).font(.system(size: 13, weight: .semibold))
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .frame(width: 164, height: 146)
        .background(Card())
        .accessibilityElement(children: .combine)
    }
}

/// A checkbox with a line of explanation under its title.
private struct Choice: View {
    let title: String
    let text: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                Text(text).font(.system(size: 11)).foregroundColor(.secondary)
            }
        }
        .toggleStyle(.checkbox)
        .focusable(false)
    }
}

private struct PresetCard: View {
    let preset: IslandPreset
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                // The top of a screen with this preset's notch, drawn larger than life so the sizes are easy to tell apart.
                let v = preset.values(base: CGSize(width: 10, height: 10))
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.07))
                    Rectangle().fill(Color.primary.opacity(0.07)).frame(height: 9)
                    NotchMini(width: 30 + v.width * 2.2, height: 8 + v.height * 0.8)
                }
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .frame(width: 128, height: 72)
                Text(preset.title).font(.system(size: 13, weight: selected ? .semibold : .regular))
            }
            .padding(14)
            .background(Card(selected: selected))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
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
