import AppKit
import SwiftUI
import Combine

enum IslandState: Equatable {
    /// Just the notch.
    case closed
    /// Music is playing: artwork on the left, sound bars on the right.
    case compact
    /// Opened by hover or click: the full player.
    case expanded
    /// A live activity: the island stretches into a wide pill for a moment, like "Charging 80%".
    case activity
}

/// Decides what the island shows and how big it is in each state.
final class IslandModel: ObservableObject {
    let settings: IslandSettings
    let player: NowPlaying
    let activities: LiveActivities
    /// The star in the player, for songs playing in Apple Music.
    let favorite: MusicFavorite
    /// Where the sound plays, for the button at the right of the player.
    let outputs = OutputDevices()

    @Published private(set) var isExpanded = false
    /// False until the island has popped in after launch.
    @Published var appeared = false
    /// The apps in the island, looked up once whenever the list changes.
    @Published private(set) var apps: [IslandApp] = []
    /// Apps are being dragged over the island.
    @Published private(set) var dropTargeted = false
    /// Set by the controller: opens the island when apps are dragged over it.
    var onDragOver: (() -> Void)?

    private var cancellables = Set<AnyCancellable>()

    init(settings: IslandSettings, player: NowPlaying, activities: LiveActivities? = nil) {
        self.settings = settings
        self.player = player
        self.activities = activities ?? LiveActivities(settings: settings)
        self.favorite = MusicFavorite(player: player)
        outputs.start()
        settings.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        self.activities.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        player.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        settings.$apps
            .map { $0.compactMap(IslandApp.init(id:)) }
            .sink { [weak self] in self?.apps = $0 }
            .store(in: &cancellables)
        // Reduce Motion can be switched while the app runs.
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
    }

    var state: IslandState {
        if isExpanded { return .expanded }
        if activities.banner != nil, band >= 20 { return .activity }
        if showsTimer, band >= 20 { return .compact }
        // Below 20 points there's no room for the artwork, so a very low island stays plain.
        if settings.showMusicWhilePlaying, player.isPlaying, player.hasSession, band >= 20 { return .compact }
        return .closed
    }

    var animation: Animation {
        // With Reduce Motion on in System Settings › Accessibility › Display, the island opens without bouncing.
        let bounce = settings.springAnimation && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // Like the Dynamic Island: a lively spring that overshoots a little as the island changes shape.
        return bounce ? .spring(response: 0.5, dampingFraction: 0.72) : .easeInOut(duration: 0.2)
    }

    func setExpanded(_ expanded: Bool) {
        guard isExpanded != expanded else { return }
        isExpanded = expanded
        if expanded {
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        }
    }

    // MARK: Geometry

    /// How far the shoulders reach out on each side.
    var shoulder: CGFloat { min(CGFloat(settings.topRadius) * IslandShape.extentFactor, CGFloat(settings.height) / 2) }

    /// The top strip where the compact content sits, as tall as a notch.
    var band: CGFloat { min(CGFloat(settings.height), 44) }

    /// Room at the top of the open island that a real notch would cover.
    var topInset: CGFloat {
        let notch = settings.resolvedScreen?.naturalNotchSize.height ?? 32
        return max(min(CGFloat(settings.height), notch), 24)
    }

    var wing: CGFloat { band + 10 }

    private var closedWidth: CGFloat { CGFloat(settings.width) + 2 * shoulder }

    /// The real notch in the middle of the top edge, where nothing can be seen; zero on screens without one.
    /// Live activities keep their words to the left and right of it, like the Dynamic Island around the camera.
    var notchGap: CGFloat {
        guard let screen = settings.resolvedScreen, screen.safeAreaInsets.top > 0 else { return 0 }
        return screen.naturalNotchSize.width + 8
    }

    /// Headphones get two lines, like AirPods connecting on an iPhone, so their pill is a little taller.
    private var activityIsTall: Bool {
        if case .headphones = activities.banner?.kind { return true }
        return false
    }

    /// A timer and music at once: the timer takes the island and the music moves into a small round
    /// bubble beside it, like two live activities in the Dynamic Island.
    func showsMusicBubble(in state: IslandState) -> Bool {
        state == .compact && showsTimer && settings.showMusicWhilePlaying && player.isPlaying && player.hasSession
    }

    static let bubbleGap: CGFloat = 6
    var bubbleSize: CGFloat { band }
    /// How far the bubble reaches out beside the island.
    var bubbleRoom: CGFloat { bubbleSize + Self.bubbleGap }

    /// Height of the row of apps at the bottom of the open island.
    static let appRowHeight: CGFloat = 64

    /// The open island shows the row of apps when there are some, or while apps are dragged over it.
    var showsAppRow: Bool { settings.showApps && (!apps.isEmpty || dropTargeted) }

    /// Height of the timer's row in the open island.
    static let timerRowHeight: CGFloat = 60

    /// A timer runs (or waits, paused), so the island shows it.
    var showsTimer: Bool { settings.timerActivity && activities.timer.isActive }

    func size(for state: IslandState) -> CGSize { size(for: state, appRow: showsAppRow, timerRow: showsTimer) }

    func size(for state: IslandState, appRow: Bool, timerRow: Bool = false) -> CGSize {
        let height = CGFloat(settings.height)
        let screen = settings.resolvedScreen?.frame.size ?? CGSize(width: 4000, height: 4000)
        let size: CGSize
        switch state {
        case .closed: size = CGSize(width: closedWidth, height: height)
        case .compact: size = CGSize(width: closedWidth + 2 * wing, height: height)
        case .activity:
            size = CGSize(width: max(closedWidth + 2 * wing + 110, 400, notchGap + 280),
                          height: activityIsTall ? max(height, 48) : height)
        case .expanded:
            size = CGSize(width: max(460, closedWidth + 2 * wing + 40),
                          height: max(topInset + 168 + (appRow ? Self.appRowHeight : 0) + (timerRow ? Self.timerRowHeight : 0), height))
        }
        return CGSize(width: min(size.width, screen.width), height: min(size.height, screen.height))
    }

    func radii(for state: IslandState) -> (bottom: CGFloat, top: CGFloat) {
        let bottom = CGFloat(settings.bottomRadius), top = CGFloat(settings.topRadius)
        switch state {
        case .closed:
            return (bottom, top)
        case .compact, .activity:
            // While it shows something it rounds off into a pill, like the Dynamic Island,
            // as far as its height allows.
            let h = size(for: state).height
            let topExtent = min(top * IslandShape.extentFactor, h * 0.5)
            let pill = (h - topExtent) / IslandShape.extentFactor
            return (max(bottom, min(pill, 26)), top)
        case .expanded:
            return (max(bottom, 36), top)
        }
    }
}

// MARK: - Apps

extension IslandModel {
    /// Whether apps can be added by dragging them onto the island right now.
    var acceptsApps: Bool { settings.showApps && settings.openMode != .never && apps.count < IslandSettings.maxApps }

    /// The apps in the current drag, read straight from the drag pasteboard.
    func draggedApps() -> [URL] {
        let urls = NSPasteboard(name: .drag).readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        return urls.filter { IslandApp.id(for: $0) != nil }
    }

    func setDropTargeted(_ on: Bool) {
        if on {
            guard acceptsApps, !draggedApps().isEmpty else { return }
            dropTargeted = true
            onDragOver?()
        } else {
            dropTargeted = false
        }
    }

    /// Adds the dragged apps. Returns false when none could be added.
    func dropApps() -> Bool {
        dropTargeted = false
        let added = settings.addApps(draggedApps())
        if added > 0 { NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) }
        return added > 0
    }

    func chooseApps() {
        AppPicker.choose { [weak self] urls in self?.settings.addApps(urls) }
    }
}
