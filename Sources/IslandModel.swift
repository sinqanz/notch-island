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
}

/// Decides what the island shows and how big it is in each state.
final class IslandModel: ObservableObject {
    let settings: IslandSettings
    let player: NowPlaying

    @Published private(set) var isExpanded = false
    /// False until the island has popped in after launch.
    @Published var appeared = false

    private var cancellables = Set<AnyCancellable>()

    init(settings: IslandSettings, player: NowPlaying) {
        self.settings = settings
        self.player = player
        settings.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        player.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        // Reduce Motion can be switched while the app runs.
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
    }

    var state: IslandState {
        if isExpanded { return .expanded }
        // Below 20 points there's no room for the artwork, so a very low island stays plain.
        if settings.showMusicWhilePlaying, player.isPlaying, player.hasSession, band >= 20 { return .compact }
        return .closed
    }

    var animation: Animation {
        // With Reduce Motion on in System Settings › Accessibility › Display, the island opens without bouncing.
        let bounce = settings.springAnimation && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        return bounce ? .spring(response: 0.42, dampingFraction: 0.76) : .easeInOut(duration: 0.2)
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

    func size(for state: IslandState) -> CGSize {
        let height = CGFloat(settings.height)
        let screen = settings.resolvedScreen?.frame.size ?? CGSize(width: 4000, height: 4000)
        let size: CGSize
        switch state {
        case .closed: size = CGSize(width: closedWidth, height: height)
        case .compact: size = CGSize(width: closedWidth + 2 * wing, height: height)
        case .expanded: size = CGSize(width: max(460, closedWidth + 2 * wing + 40), height: max(topInset + 168, height))
        }
        return CGSize(width: min(size.width, screen.width), height: min(size.height, screen.height))
    }

    func radii(for state: IslandState) -> (bottom: CGFloat, top: CGFloat) {
        let bottom = CGFloat(settings.bottomRadius), top = CGFloat(settings.topRadius)
        return state == .expanded ? (max(bottom, 28), top) : (bottom, top)
    }
}
