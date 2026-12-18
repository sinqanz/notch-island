import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Everything inside the island window: the black notch and what it shows.
struct IslandRootView: View {
    @ObservedObject var model: IslandModel
    /// Shows one state no matter what, for rendering screenshots.
    var fixedState: IslandState?

    var body: some View {
        let state = fixedState ?? model.state
        let size = model.size(for: state)
        let radii = model.radii(for: state)
        let shown = fixedState != nil || model.appeared
        let shape = NotchShape(bottomRadius: radii.bottom, topRadius: radii.top)

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                shape.fill(Color.black)
                IslandContent(model: model, player: model.player, state: state)
            }
            .frame(width: shown ? size.width : size.width * 0.55, height: shown ? size.height : size.height * 0.6)
            .clipShape(shape)
            .contentShape(shape)
            .onTapGesture { model.tapped() }
            // Apps dragged onto the island land in its row of apps. Not while rendering screenshots,
            // which can't draw a drop target.
            .modifier(AppDropTarget(model: model, isActive: fixedState == nil))
            .overlay(alignment: .topTrailing) {
                if model.showsMusicBubble(in: state) {
                    MusicBubble(model: model, player: model.player)
                        .offset(x: model.bubbleRoom)
                        .transition(.scale(scale: 0.3, anchor: .leading).combined(with: .opacity))
                }
            }
            .shadow(color: .black.opacity(state == .expanded ? 0.3 : 0), radius: 14, x: 0, y: 6)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.isRenderingPicture, fixedState != nil)
        // The island is always black, so it's always dark, also with the Mac in light mode.
        // Otherwise the timer and output buttons come out black on black.
        .environment(\.colorScheme, .dark)
        .animation(model.animation, value: state)
        .animation(model.animation, value: size)
        .animation(model.animation, value: radii.bottom)
        .animation(model.animation, value: shown)
    }
}

extension IslandModel {
    func tapped() {
        guard settings.openMode != .never else { return }
        setExpanded(true)
    }
}

private struct IslandContent: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var player: NowPlaying
    let state: IslandState

    var body: some View {
        ZStack(alignment: .top) {
            // Like the Dynamic Island, content comes into focus as the island grows, and blurs away as it shrinks.
            if state == .compact {
                CompactPlayer(model: model, player: player)
                    .transition(.asymmetric(insertion: .islandFocus(scale: 0.8).animation(.easeOut(duration: 0.3).delay(0.06)),
                                            removal: .islandFocus(scale: 0.8).animation(.easeIn(duration: 0.12))))
            }
            if state == .activity, let banner = model.activities.banner {
                ActivityBanner(model: model, banner: banner)
                    .id(banner.id)
                    .transition(.asymmetric(insertion: .islandFocus(scale: 0.9).animation(.easeOut(duration: 0.3).delay(0.08)),
                                            removal: .islandFocus(scale: 0.9).animation(.easeIn(duration: 0.12))))
            }
            if state == .expanded {
                ExpandedPlayer(model: model, player: player)
                    .transition(.asymmetric(insertion: .islandFocus(scale: 0.92).animation(.easeOut(duration: 0.32).delay(0.1)),
                                            removal: .islandFocus(scale: 0.92).animation(.easeIn(duration: 0.12))))
            }
        }
    }
}

// MARK: - Live activities

/// The pill for a moment, laid out like the Dynamic Island: what happened on the left, the detail on the right,
/// with the real notch (if there is one) kept clear in between.
private struct ActivityBanner: View {
    @ObservedObject var model: IslandModel
    let banner: LiveActivities.Banner

    static let green = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let red = Color(red: 1, green: 0.27, blue: 0.23)

    var body: some View {
        let size = model.size(for: .activity)
        content
            .font(.system(size: 14, weight: .semibold).monospacedDigit())
            .foregroundColor(.white)
            .lineLimit(1)
            .padding(.horizontal, model.shoulder + 18)
            .frame(width: size.width, height: rowHeight(in: size))
            .accessibilityElement(children: .combine)
    }

    private func rowHeight(in size: CGSize) -> CGFloat {
        if case .headphones = banner.kind { return min(size.height, max(model.band, 48)) }
        return model.band
    }

    @ViewBuilder private var content: some View {
        switch banner.kind {
        case let .power(percent, charging):
            Split(gap: model.notchGap) {
                Text(charging ? "Charging" : "Plugged In")
            } trailing: {
                BatteryLevel(percent: percent, color: Self.green, bolt: charging)
            }
        case let .lowBattery(percent):
            Split(gap: model.notchGap) {
                Text("Low Battery")
            } trailing: {
                BatteryLevel(percent: percent, color: Self.red, bolt: false)
            }
        case let .headphones(name, symbol):
            // Two lines, like AirPods connecting on an iPhone.
            Split(gap: model.notchGap) {
                HStack(spacing: 11) {
                    Image(systemName: symbol)
                        .font(.system(size: 21, weight: .regular))
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Connected")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                        Text(name)
                    }
                }
            } trailing: {
                EmptyView()
            }
        case .timerDone:
            Split(gap: model.notchGap) {
                HStack(spacing: 7) {
                    Image(systemName: "timer")
                    Text("Timer Done")
                }
                .foregroundColor(TimerRow.orange)
            } trailing: {
                Text("0:00").font(.system(size: 17, weight: .semibold).monospacedDigit()).foregroundColor(TimerRow.orange)
            }
        case let .volume(level, muted):
            let symbol = muted || level == 0 ? "speaker.slash.fill" : (level < 0.34 ? "speaker.wave.1.fill" : (level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"))
            let icon = Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 26, alignment: .leading)
            let bar = VolumeBar(level: muted ? 0 : Double(level))
                .accessibilityLabel(muted ? "Muted" : "Volume \(Int((level * 100).rounded())) percent")
            if model.notchGap > 0 {
                Split(gap: model.notchGap) { icon } trailing: { bar }
            } else {
                HStack(spacing: 8) { icon; bar }
            }
        }
    }
}

/// Lays out a live activity like the Dynamic Island around its camera: one part on the left,
/// one on the right, and a gap in between where a real notch would hide anything.
private struct Split<Leading: View, Trailing: View>: View {
    let gap: CGFloat
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            leading.frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: gap)
            trailing.frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

/// "80%" and a small battery, in green or red.
private struct BatteryLevel: View {
    let percent: Int
    let color: Color
    let bolt: Bool

    var body: some View {
        HStack(spacing: 7) {
            Text("\(percent)%").foregroundColor(color)
            BatteryGlyph(level: Double(percent) / 100, color: color, bolt: bolt)
        }
    }
}

/// The music, in a small round bubble beside the island while a timer has the island itself.
private struct MusicBubble: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var player: NowPlaying

    var body: some View {
        let d = model.bubbleSize
        ZStack {
            Circle().fill(Color.black)
            SoundBars(color: player.accent, isPlaying: player.isPlaying, height: d * 0.36)
        }
        .frame(width: d, height: d)
        .contentShape(Circle())
        .onTapGesture { model.tapped() }
        .accessibilityElement()
        .accessibilityLabel("Now Playing: \(player.title)")
        .accessibilityAddTraits(.isButton)
    }
}

/// Comes into focus: from blurred, faded and a little smaller, to sharp. Content in the Dynamic Island appears like this.
private struct IslandFocus: ViewModifier, Animatable {
    /// 1 is hidden, 0 is fully there.
    var amount: CGFloat
    let scale: CGFloat

    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        content
            .blur(radius: 8 * amount)
            .opacity(1 - amount)
            .scaleEffect(1 - (1 - scale) * amount, anchor: .top)
    }
}

extension AnyTransition {
    static func islandFocus(scale: CGFloat) -> AnyTransition {
        .modifier(active: IslandFocus(amount: 1, scale: scale), identity: IslandFocus(amount: 0, scale: scale))
    }
}

// MARK: - Timer

/// The timer while it runs: pause or go on, stop, and the time left in large orange digits, like on an iPhone.
private struct TimerRow: View {
    @ObservedObject var timer: IslandTimer

    static let orange = Color(red: 1, green: 0.62, blue: 0.04)

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1)
            HStack(spacing: 10) {
                Button { timer.isPaused ? timer.resume() : timer.pause() } label: {
                    Image(systemName: timer.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Self.orange)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Self.orange.opacity(0.22)))
                }
                .buttonStyle(RoundPressStyle())
                .accessibilityLabel(timer.isPaused ? "Resume Timer" : "Pause Timer")
                Button { timer.stop() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Color.white.opacity(0.16)))
                }
                .buttonStyle(RoundPressStyle())
                .accessibilityLabel("Stop Timer")
                Spacer(minLength: 8)
                Text("Timer").font(.system(size: 14, weight: .semibold)).foregroundColor(Self.orange)
                TimelineView(.periodic(from: .now, by: 0.5)) { context in
                    Text(IslandTimer.format(timer.remaining(at: context.date)))
                        .font(.system(size: 30, weight: .light).monospacedDigit())
                        .foregroundColor(Self.orange)
                        .opacity(timer.isPaused ? 0.6 : 1)
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
}

/// True while the island is drawn into a picture (`--render-island`), which can't draw menus or drop targets.
private struct RenderingPictureKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var isRenderingPicture: Bool {
        get { self[RenderingPictureKey.self] }
        set { self[RenderingPictureKey.self] = newValue }
    }
}

/// A small timer symbol in the top strip of the open island; it offers a few lengths to start one.
private struct TimerMenu: View {
    let timer: IslandTimer
    @Environment(\.isRenderingPicture) private var isRenderingPicture

    var body: some View {
        if isRenderingPicture {
            Image(systemName: "timer").font(.system(size: 13, weight: .semibold)).foregroundColor(.white.opacity(0.75))
        } else {
            menu
        }
    }

    private var menu: some View {
        Menu {
            ForEach(IslandTimer.presets, id: \.self) { minutes in
                Button(minutes == 60 ? "1 Hour" : "\(minutes) Minute\(minutes == 1 ? "" : "s")") { timer.start(seconds: Double(minutes) * 60) }
            }
        } label: {
            Image(systemName: "timer").font(.system(size: 13, weight: .semibold)).foregroundColor(.white.opacity(0.75))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Start a Timer")
        .accessibilityLabel("Start a Timer")
    }
}

/// Shrinks a little while pressed, like the round buttons on an iPhone.
private struct RoundPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// A slim white bar, filled as far as the volume goes.
private struct VolumeBar: View {
    let level: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.2))
                Capsule().fill(Color.white).frame(width: geo.size.width * min(max(level, 0), 1))
            }
        }
        .frame(height: 6)
        .animation(.spring(response: 0.25, dampingFraction: 0.9), value: level)
    }
}

/// A small battery like the one in the menu bar, filled as far as it's charged.
struct BatteryGlyph: View {
    let level: Double
    let color: Color
    let bolt: Bool

    var body: some View {
        HStack(spacing: 1.5) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Color.white.opacity(0.35), lineWidth: 1.2)
                RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                    .fill(color)
                    .frame(width: max(3, 21 * min(max(level, 0), 1)))
                    .padding(2.2)
                if bolt {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.5), radius: 1)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(width: 27, height: 13)
            RoundedRectangle(cornerRadius: 1).fill(Color.white.opacity(0.35)).frame(width: 2, height: 5)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Compact: music playing, island closed

private struct CompactPlayer: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var player: NowPlaying

    var body: some View {
        let size = model.size(for: .compact)
        HStack {
            if model.showsTimer {
                // A running timer takes the closed island, like on an iPhone.
                let timer = model.activities.timer
                Image(systemName: timer.isPaused ? "pause.fill" : "timer")
                    .font(.system(size: model.band * 0.42, weight: .semibold))
                    .foregroundColor(TimerRow.orange)
                Spacer(minLength: 0)
                TimelineView(.periodic(from: .now, by: 0.5)) { context in
                    Text(IslandTimer.format(timer.remaining(at: context.date)))
                        .font(.system(size: min(15, model.band * 0.42), weight: .semibold).monospacedDigit())
                        .foregroundColor(TimerRow.orange)
                }
            } else {
                Artwork(image: player.artwork, appIcon: player.appIcon, size: model.band - 12, radius: 6)
                Spacer(minLength: 0)
                SoundBars(color: player.accent, isPlaying: player.isPlaying, height: model.band * 0.4)
            }
        }
        .padding(.horizontal, model.shoulder + 9)
        .frame(width: size.width, height: model.band)
    }
}

// MARK: - Expanded: the full player

private struct ExpandedPlayer: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var player: NowPlaying

    var body: some View {
        let size = model.size(for: .expanded)
        VStack(spacing: 0) {
            // The strip a real notch would cover: the playing app on the left, the timer on the right.
            HStack {
                if let icon = player.appIcon {
                    Image(nsImage: icon).resizable().frame(width: 15, height: 15)
                }
                Spacer()
                if model.settings.timerActivity && !model.activities.timer.isActive {
                    TimerMenu(timer: model.activities.timer)
                }
            }
            .padding(.horizontal, model.shoulder + 24)
            .frame(height: model.topInset)

            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    // Clicking the cover brings the music app to the front.
                    Button { player.openApp() } label: {
                        Artwork(image: player.artwork, appIcon: player.appIcon, size: 58, radius: 13)
                    }
                    .buttonStyle(.plain)
                    // Only clickable when the app is known, but never greyed out: it's the cover, not a control.
                    .allowsHitTesting(player.appBundleIdentifier != nil)
                    .help("Open the app that's playing")
                    .accessibilityLabel("Open the app that's playing")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.hasSession ? player.title : "Not Playing")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                        Text(player.hasSession ? player.artist : "Play something in Music or Spotify")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    .lineLimit(1)
                    Spacer(minLength: 8)
                    // Beside the song, in the colour of its cover, like the Dynamic Island.
                    if player.hasSession {
                        SoundBars(color: player.accent, isPlaying: player.isPlaying, height: 18)
                            .padding(.trailing, 4)
                    }
                }

                if player.hasSession, player.duration > 0 {
                    ProgressRow(player: player)
                } else {
                    Color.clear.frame(height: 14)
                }

                // The star on the left, the transport in the middle, where the sound plays on the right.
                HStack(spacing: 0) {
                    FavoriteButton(favorite: model.favorite, isAvailable: model.favorite.isAvailable)
                        .frame(width: 40, alignment: .leading)
                    Spacer(minLength: 0)
                    HStack(spacing: 28) {
                        // VoiceOver would otherwise read out the symbol names, like "backward.fill".
                        Button { player.send(.previous) } label: { Image(systemName: "backward.fill") }
                            .buttonStyle(IslandButtonStyle(size: 19))
                            .accessibilityLabel("Previous Track")
                        Button { player.send(.togglePlayPause) } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        }
                        .buttonStyle(IslandButtonStyle(size: 27))
                        .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                        Button { player.send(.next) } label: { Image(systemName: "forward.fill") }
                            .buttonStyle(IslandButtonStyle(size: 19))
                            .accessibilityLabel("Next Track")
                    }
                    .disabled(!player.hasSession)
                    Spacer(minLength: 0)
                    OutputMenu(outputs: model.outputs)
                        .frame(width: 40, alignment: .trailing)
                }
            }
            .padding(.horizontal, model.shoulder + 24)
            .padding(.top, 2)

            Spacer(minLength: 0)

            if model.showsTimer {
                TimerRow(timer: model.activities.timer)
                    .padding(.horizontal, model.shoulder + 22)
                    .frame(height: IslandModel.timerRowHeight)
                    .transition(.opacity)
            }

            if model.showsAppRow {
                AppShelf(model: model)
                    .frame(height: IslandModel.appRowHeight)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        // Plugging into the headphone jack changes no device, so look again each time the island opens.
        .onAppear { model.outputs.reload() }
    }
}

/// The star: adds the song to your favorites in Apple Music, or takes it off again.
private struct FavoriteButton: View {
    @ObservedObject var favorite: MusicFavorite
    let isAvailable: Bool

    var body: some View {
        if isAvailable {
            Button { favorite.toggle() } label: {
                Image(systemName: favorite.isFavorite ? "star.fill" : "star")
            }
            .buttonStyle(IslandButtonStyle(size: 16))
            .help(favorite.isFavorite ? "Remove from Favorites" : "Add to Favorites")
            .accessibilityLabel(favorite.isFavorite ? "Remove from Favorites" : "Add to Favorites")
        }
    }
}

/// Where the sound plays: the speakers, headphones or AirPlay device in use, and a menu to switch,
/// like the sound menu in Control Center.
private struct OutputMenu: View {
    @ObservedObject var outputs: OutputDevices
    @Environment(\.isRenderingPicture) private var isRenderingPicture

    var body: some View {
        let icon = Image(systemName: outputs.selected?.symbol ?? "hifispeaker")
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(.white.opacity(0.85))
        if isRenderingPicture {
            icon
        } else {
            Menu {
                Picker("Play Sound Through", selection: Binding(
                    get: { outputs.selectedID },
                    set: { id in if let device = outputs.devices.first(where: { $0.id == id }) { outputs.select(device) } }
                )) {
                    ForEach(outputs.devices) { device in
                        Text(device.name).tag(device.id)
                    }
                }
                .pickerStyle(.inline)
                Divider()
                Button("Sound Settings…") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.sound") { NSWorkspace.shared.open(url) }
                }
            } label: {
                icon
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(outputs.selected.map { "Playing Through \($0.name)" } ?? "Choose Where Sound Plays")
            .accessibilityLabel("Output")
            .accessibilityValue(outputs.selected?.name ?? "")
        }
    }
}

// MARK: - Apps

/// The row of apps at the bottom of the open island.
private struct AppShelf: View {
    @ObservedObject var model: IslandModel
    @State private var hovered: String?

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1)
            HStack(spacing: 6) {
                if model.dropTargeted {
                    DropZone()
                } else {
                    ForEach(model.apps) { app in
                        Button(action: app.open) {
                            Image(nsImage: app.icon).resizable().interpolation(.high).frame(width: 34, height: 34)
                        }
                        .buttonStyle(AppIconButtonStyle { hovered = $0 ? app.name : (hovered == app.name ? nil : hovered) })
                        .accessibilityLabel("Open \(app.name)")
                        .contextMenu {
                            Button("Open \(app.name)", action: app.open)
                            Button("Show in Finder", action: app.showInFinder)
                            Divider()
                            Button("Remove from Island") { model.settings.removeApp(app.id) }
                        }
                    }
                    if model.apps.count < IslandSettings.maxApps {
                        Button { model.chooseApps() } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white.opacity(0.75))
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(Color.white.opacity(0.1)))
                        }
                        .buttonStyle(AppIconButtonStyle { hovered = $0 ? "Add Apps…" : (hovered == "Add Apps…" ? nil : hovered) })
                        .accessibilityLabel("Add apps to the island")
                    }
                    Spacer(minLength: 8)
                    if let hovered {
                        Text(hovered)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, model.shoulder + 22)
        .animation(.easeOut(duration: 0.15), value: hovered)
    }
}

/// An app icon that lifts a little and gets a soft rounded highlight on hover, like the Dock and Launchpad.
private struct AppIconButtonStyle: ButtonStyle {
    var onHover: (Bool) -> Void = { _ in }

    func makeBody(configuration: Configuration) -> some View {
        AppIconButtonBody(configuration: configuration, onHover: onHover)
    }
}

private struct AppIconButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let onHover: (Bool) -> Void
    @State private var hovering = false

    var body: some View {
        configuration.label
            .frame(width: 44, height: 44)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.2 : (hovering ? 0.12 : 0)))
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.88 : (hovering ? 1.06 : 1))
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hovering)
            .onHover { hovering = $0; onHover($0) }
    }
}

/// Shown while apps are dragged over the island.
private struct DropZone: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle.fill").font(.system(size: 15, weight: .semibold))
            Text("Drop to add to the island").font(.system(size: 13, weight: .medium))
        }
        .foregroundColor(.white.opacity(0.85))
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.07))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                )
        )
    }
}

private struct AppDropTarget: ViewModifier {
    let model: IslandModel
    let isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            content.onDrop(of: [UTType.fileURL], delegate: AppDropDelegate(model: model))
        } else {
            content
        }
    }
}

/// Lets apps be dragged onto the island. Anything that isn't an app is turned away.
private struct AppDropDelegate: DropDelegate {
    let model: IslandModel

    func validateDrop(info: DropInfo) -> Bool { model.acceptsApps && info.hasItemsConforming(to: [UTType.fileURL]) }
    func dropEntered(info: DropInfo) { model.setDropTargeted(true) }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: model.dropTargeted ? .copy : .forbidden) }
    func dropExited(info: DropInfo) { model.setDropTargeted(false) }
    func performDrop(info: DropInfo) -> Bool { model.dropApps() }
}

// MARK: - Pieces

struct Artwork: View {
    var image: NSImage?
    var appIcon: NSImage?
    var size: CGFloat
    var radius: CGFloat

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                Color.white.opacity(0.12)
                if let appIcon {
                    Image(nsImage: appIcon).resizable().frame(width: size * 0.62, height: size * 0.62)
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.42, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                }
            }
        }
        .frame(width: max(size, 1), height: max(size, 1))
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Four bars bouncing to the music, tinted with the album art's colour.
struct SoundBars: View {
    var color: Color
    var isPlaying: Bool
    var height: CGFloat

    var body: some View {
        if isPlaying {
            TimelineView(.periodic(from: .now, by: 0.16)) { context in
                bars(Self.levels(at: context.date))
            }
        } else {
            bars([0.22, 0.22, 0.22, 0.22])
        }
    }

    private func bars(_ levels: [CGFloat]) -> some View {
        HStack(spacing: max(1.5, height * 0.16)) {
            ForEach(0..<4, id: \.self) { i in
                Capsule()
                    .fill(color)
                    .frame(width: max(2, height * 0.17), height: max(2, height * levels[i]))
            }
        }
        .frame(height: height)
        .animation(.easeInOut(duration: 0.16), value: levels)
    }

    static func levels(at date: Date) -> [CGFloat] {
        let tick = Int(date.timeIntervalSinceReferenceDate / 0.16)
        return (0..<4).map { i in
            var x = UInt64(truncatingIfNeeded: tick &* 2_654_435_761 &+ (i + 1) &* 40_503)
            x ^= x >> 13
            x = x &* 0x5BD1_E995
            x ^= x >> 15
            return 0.3 + CGFloat(x % 1000) / 1000 * 0.7
        }
    }
}

/// Elapsed time, a bar you can drag to jump around in the track, and the time left.
private struct ProgressRow: View {
    @ObservedObject var player: NowPlaying
    @State private var scrub: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let duration = max(player.duration, 1)
            let elapsed = scrub ?? player.elapsed(at: context.date)
            // Podcasts and long mixes show hours too, which needs more room.
            let long = duration >= 3600
            HStack(spacing: 10) {
                Text(Self.format(elapsed)).frame(width: long ? 54 : 42, alignment: .trailing)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.22))
                        Capsule().fill(Color.white)
                            .frame(width: max(0, min(1, CGFloat(elapsed / duration))) * geo.size.width)
                    }
                    .frame(height: scrub == nil ? 5 : 8)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                scrub = Double(min(max(value.location.x / max(geo.size.width, 1), 0), 1)) * duration
                            }
                            .onEnded { _ in
                                if let scrub { player.seek(to: scrub) }
                                scrub = nil
                            }
                    )
                }
                .frame(height: 14)
                Text("-" + Self.format(max(duration - elapsed, 0))).frame(width: long ? 58 : 46, alignment: .leading)
            }
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundColor(.white.opacity(0.55))
            .animation(.easeOut(duration: 0.15), value: scrub == nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Position")
            .accessibilityValue("\(Self.format(elapsed)) of \(Self.format(duration))")
        }
    }

    static func format(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.down))
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
            : String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Round, white, Apple-style transport buttons with a soft highlight on hover.
struct IslandButtonStyle: ButtonStyle {
    var size: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        IslandButtonBody(configuration: configuration, size: size)
    }
}

private struct IslandButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let size: CGFloat
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: size, weight: .semibold))
            .foregroundColor(.white.opacity(isEnabled ? 1 : 0.35))
            .frame(width: size * 1.9, height: size * 1.9)
            .background(Circle().fill(Color.white.opacity(configuration.isPressed ? 0.2 : (hovering && isEnabled ? 0.1 : 0))))
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: hovering)
            .onHover { hovering = $0 }
    }
}
