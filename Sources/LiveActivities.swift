import AppKit
import Combine
import IOKit.ps

/// Short notices the island shows for a moment, like the live activities on an iPhone:
/// the island stretches into a wide pill, says what happened, and slides back.
final class LiveActivities: ObservableObject {
    enum Kind: Equatable {
        /// Plugged in. `charging` is false when the battery is already full.
        case power(percent: Int, charging: Bool)
        case lowBattery(percent: Int)
        /// Headphones or another sound device of your own started playing.
        case headphones(name: String, symbol: String)
        /// The volume, from 0 to 1.
        case volume(level: Float, muted: Bool)
        /// The island's timer ran out.
        case timerDone
    }

    struct Banner: Equatable {
        let id = UUID()
        var kind: Kind
    }

    @Published private(set) var banner: Banner?

    private let settings: IslandSettings
    private var hideWork: DispatchWorkItem?
    private var battery: BatteryMonitor?
    private var audio: AudioMonitor?
    private var timerChanges: AnyCancellable?

    /// The countdown in the island. While it runs, the closed island shows the time left.
    let timer = IslandTimer()

    init(settings: IslandSettings) {
        self.settings = settings
        timerChanges = timer.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }
        timer.onFinish = { [weak self] in
            self?.show(.timerDone, for: 6)
            NSSound(named: "Glass")?.play()
        }
    }

    /// Starts watching the Mac. Kept apart from `init`, so pictures and tests can use activities without it.
    func start() {
        let monitor = BatteryMonitor()
        monitor.onChange = { [weak self] old, new in self?.batteryChanged(from: old, to: new) }
        monitor.start()
        battery = monitor

        let audio = AudioMonitor()
        audio.onOutputChange = { [weak self] output in
            guard let self, self.settings.headphonesActivity else { return }
            self.show(.headphones(name: output.name, symbol: output.symbol))
        }
        audio.onVolumeChange = { [weak self] level, muted in
            guard let self, self.settings.volumeActivity else { return }
            self.show(.volume(level: level, muted: muted), for: 1.6)
        }
        audio.start()
        self.audio = audio
    }

    func show(_ kind: Kind, for seconds: Double = 3) {
        banner = Banner(kind: kind)
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.banner = nil }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func dismiss() {
        hideWork?.cancel()
        banner = nil
    }

    // MARK: Battery

    func batteryChanged(from old: BatteryMonitor.State?, to new: BatteryMonitor.State) {
        guard settings.batteryActivity, let old else { return }
        if new.pluggedIn && !old.pluggedIn {
            show(.power(percent: new.percent, charging: new.charging))
        } else if !new.pluggedIn {
            // Like the iPhone: a warning when the battery drops to 20 %, and again at 10 %.
            for level in [20, 10] where old.percent > level && new.percent <= level {
                show(.lowBattery(percent: new.percent), for: 4)
            }
        }
    }
}

/// Reads the internal battery and calls back whenever macOS reports a change.
final class BatteryMonitor {
    struct State: Equatable {
        var percent: Int
        var pluggedIn: Bool
        var charging: Bool
    }

    /// The previous state (nil the first time) and the new one.
    var onChange: ((State?, State) -> Void)?
    private(set) var state: State?
    private var source: CFRunLoopSource?

    func start() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue().refresh()
        }, context)?.takeRetainedValue() else { return }
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        refresh()
    }

    deinit {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode) }
    }

    func refresh() {
        guard let new = Self.read(), new != state else { return }
        let old = state
        state = new
        onChange?(old, new)
    }

    /// The internal battery, or nil on a Mac without one.
    static func read() -> State? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            return State(percent: Int((Double(current) / Double(max) * 100).rounded()),
                         pluggedIn: d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue,
                         charging: d[kIOPSIsChargingKey] as? Bool ?? false)
        }
        return nil
    }
}
