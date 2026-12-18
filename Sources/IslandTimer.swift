import Foundation

/// A countdown that lives in the island, like a timer on an iPhone's Dynamic Island.
final class IslandTimer: ObservableObject {
    /// When it runs out; nil while paused or stopped.
    @Published private(set) var endDate: Date?
    /// What was left when it was paused.
    @Published private(set) var pausedRemaining: TimeInterval?

    /// Called when the time is up.
    var onFinish: (() -> Void)?
    private var finishWork: DispatchWorkItem?

    /// The choices in the menus, in minutes.
    static let presets = [1, 3, 5, 10, 15, 25, 45, 60]

    var isActive: Bool { endDate != nil || pausedRemaining != nil }
    var isPaused: Bool { pausedRemaining != nil }

    func remaining(at date: Date = Date()) -> TimeInterval {
        if let pausedRemaining { return pausedRemaining }
        guard let endDate else { return 0 }
        return max(0, endDate.timeIntervalSince(date))
    }

    func start(seconds: TimeInterval) {
        pausedRemaining = nil
        endDate = Date().addingTimeInterval(seconds)
        scheduleFinish()
    }

    func pause() {
        guard let endDate else { return }
        finishWork?.cancel()
        pausedRemaining = max(0, endDate.timeIntervalSinceNow)
        self.endDate = nil
    }

    func resume() {
        guard let pausedRemaining else { return }
        self.pausedRemaining = nil
        endDate = Date().addingTimeInterval(pausedRemaining)
        scheduleFinish()
    }

    func stop() {
        finishWork?.cancel()
        endDate = nil
        pausedRemaining = nil
    }

    private func scheduleFinish() {
        finishWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.endDate = nil
            self.pausedRemaining = nil
            self.onFinish?()
        }
        finishWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + remaining(), execute: work)
    }

    /// "4:59", or "1:04:59" from an hour on. Rounds up, so it never shows 0:00 while time is left.
    static func format(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.up))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
