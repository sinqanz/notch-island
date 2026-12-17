import AppKit
import SwiftUI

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
            .shadow(color: .black.opacity(state == .expanded ? 0.3 : 0), radius: 14, x: 0, y: 6)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
            if state == .compact {
                CompactPlayer(model: model, player: player)
                    .transition(.opacity.combined(with: .scale(scale: 0.85)))
            }
            if state == .expanded {
                ExpandedPlayer(model: model, player: player)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.94, anchor: .top))
                            .animation(.easeOut(duration: 0.24).delay(0.1)),
                        removal: .opacity.animation(.easeIn(duration: 0.1))
                    ))
            }
        }
    }
}

// MARK: - Compact: music playing, island closed

private struct CompactPlayer: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var player: NowPlaying

    var body: some View {
        let size = model.size(for: .compact)
        HStack {
            Artwork(image: player.artwork, appIcon: player.appIcon, size: model.band - 12, radius: 6)
            Spacer(minLength: 0)
            SoundBars(color: player.accent, isPlaying: player.isPlaying, height: model.band * 0.4)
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
            // The strip a real notch would cover: the source app on the left, sound bars on the right.
            HStack {
                if let icon = player.appIcon {
                    Image(nsImage: icon).resizable().frame(width: 16, height: 16)
                }
                Spacer()
                if player.hasSession {
                    SoundBars(color: player.accent, isPlaying: player.isPlaying, height: 13)
                }
            }
            .padding(.horizontal, model.shoulder + 22)
            .frame(height: model.topInset)

            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    // Clicking the cover brings the music app to the front.
                    Button { player.openApp() } label: {
                        Artwork(image: player.artwork, appIcon: player.appIcon, size: 56, radius: 12)
                    }
                    .buttonStyle(.plain)
                    // Only clickable when the app is known, but never greyed out: it's the cover, not a control.
                    .allowsHitTesting(player.appBundleIdentifier != nil)
                    .help("Open the app that's playing")
                    .accessibilityLabel("Open the app that's playing")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(player.hasSession ? player.title : "Not Playing")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                        Text(player.hasSession ? player.artist : "Play something in Music or Spotify")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }

                if player.hasSession, player.duration > 0 {
                    ProgressRow(player: player)
                } else {
                    Color.clear.frame(height: 14)
                }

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
            }
            .padding(.horizontal, model.shoulder + 22)
            .padding(.top, 4)

            Spacer(minLength: 0)
        }
        .frame(width: size.width, height: size.height)
    }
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
