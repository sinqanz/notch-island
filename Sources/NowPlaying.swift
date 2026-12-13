import AppKit
import SwiftUI
import CoreImage

/// What's playing on the Mac right now, and the controls for it.
///
/// On macOS 13 – 15.3 this uses the system's Now Playing information, which covers Music, Spotify,
/// Podcasts and audio or video in the browser. macOS 15.4 and later no longer share that with other
/// apps, so there Notch Island asks Music and Spotify directly (macOS asks you once for permission).
final class NowPlaying: ObservableObject {
    struct Snapshot: Equatable {
        var title = ""
        var artist = ""
        var album = ""
        var artworkData: Data?
        var duration: Double = 0
        var elapsed: Double = 0
        var timestamp = Date()
        var isPlaying = false
        var bundleIdentifier: String?
    }

    enum Command { case togglePlayPause, next, previous }

    @Published private(set) var title = ""
    @Published private(set) var artist = ""
    @Published private(set) var artwork: NSImage?
    @Published private(set) var accent = Color.white
    @Published private(set) var duration: Double = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var appIcon: NSImage?
    @Published private(set) var appBundleIdentifier: String?
    private(set) var elapsedAtTimestamp: Double = 0
    private(set) var timestamp = Date()

    var hasSession: Bool { !title.isEmpty }

    private var backend: NowPlayingBackend?
    private var artworkKey: Data?
    private var refreshTimer: Timer?

    init(backend: NowPlayingBackend? = NowPlaying.makeBackend()) {
        self.backend = backend
        backend?.onUpdate = { [weak self] snapshot in self?.apply(snapshot) }
        backend?.start()
        // A safety net in case a change notification goes missing. The scripting backend asks
        // every 1.5 seconds on its own, so it doesn't need a second timer.
        if backend is MediaRemoteBackend {
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in
                self?.backend?.refresh()
            }
        }
    }

    static func makeBackend() -> NowPlayingBackend? {
        if UserDefaults.standard.string(forKey: "NowPlayingBackend") == "scripting" { return ScriptingBackend() }
        if #available(macOS 15.4, *) { return ScriptingBackend() }
        return MediaRemoteBackend() ?? ScriptingBackend()
    }

    /// The position in the track at `date`, counting on from the last update while playing.
    func elapsed(at date: Date = Date()) -> Double {
        let value = elapsedAtTimestamp + (isPlaying ? date.timeIntervalSince(timestamp) : 0)
        return duration > 0 ? min(max(value, 0), duration) : max(value, 0)
    }

    /// Brings the app that's playing to the front, like tapping the cover on an iPhone.
    /// Opening it the way the Dock does also works while Notch Island itself stays in the background.
    func openApp() {
        guard let id = appBundleIdentifier, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    func send(_ command: Command) {
        if command == .togglePlayPause, hasSession {
            // Answer the tap right away; the next update confirms it.
            elapsedAtTimestamp = elapsed()
            timestamp = Date()
            isPlaying.toggle()
        }
        backend?.send(command)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.backend?.refresh() }
    }

    func seek(to seconds: Double) {
        elapsedAtTimestamp = seconds
        timestamp = Date()
        objectWillChange.send()
        backend?.seek(to: seconds)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.backend?.refresh() }
    }

    /// Fills in made-up data, for screenshots and tests.
    func showDemo(title: String, artist: String, artwork: NSImage, duration: Double, elapsed: Double, app: String?) {
        self.title = title
        self.artist = artist
        self.artwork = artwork
        self.accent = Self.accentColor(of: artwork)
        self.duration = duration
        self.elapsedAtTimestamp = elapsed
        self.timestamp = Date()
        self.isPlaying = true
        if let app, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) {
            appBundleIdentifier = app
            appIcon = NSWorkspace.shared.icon(forFile: url.path)
        }
        backend = nil
        refreshTimer?.invalidate()
    }

    private func apply(_ s: Snapshot) {
        if title != s.title { title = s.title }
        if artist != s.artist { artist = s.artist }
        if duration != s.duration { duration = s.duration }
        // Most updates only confirm what the island already shows. Redraw only when the position
        // jumped (a seek, a skip) or playback started or stopped.
        let expected = elapsed(at: s.timestamp)
        let jumped = abs(expected - s.elapsed) > 0.75
        elapsedAtTimestamp = s.elapsed
        timestamp = s.timestamp
        if isPlaying != s.isPlaying {
            isPlaying = s.isPlaying
        } else if jumped {
            objectWillChange.send()
        }

        if s.artworkData != artworkKey {
            artworkKey = s.artworkData
            let image = s.artworkData.flatMap(NSImage.init(data:))
            artwork = image
            accent = image.map(Self.accentColor(of:)) ?? .white
        }

        if let id = s.bundleIdentifier, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            if appBundleIdentifier != id {
                appBundleIdentifier = id
                appIcon = NSWorkspace.shared.icon(forFile: url.path)
            }
        } else if appBundleIdentifier != nil {
            appBundleIdentifier = nil
            appIcon = nil
        }
    }

    /// The album art's average colour, brightened so it reads well on black, like Apple's own player.
    static func accentColor(of image: NSImage) -> Color {
        guard let tiff = image.tiffRepresentation, let ci = CIImage(data: tiff) else { return .white }
        let filter = CIFilter(name: "CIAreaAverage", parameters: [kCIInputImageKey: ci, kCIInputExtentKey: CIVector(cgRect: ci.extent)])
        guard let output = filter?.outputImage else { return .white }
        var px = [UInt8](repeating: 0, count: 4)
        CIContext(options: [.workingColorSpace: NSNull()]).render(output, toBitmap: &px, rowBytes: 4,
                                                                    bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                                                                    format: .RGBA8, colorSpace: nil)
        let color = NSColor(srgbRed: CGFloat(px[0]) / 255, green: CGFloat(px[1]) / 255, blue: CGFloat(px[2]) / 255, alpha: 1)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.usingColorSpace(.sRGB)?.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return Color(hue: Double(h), saturation: Double(min(s * 1.15, 0.85)), brightness: Double(max(b, 0.82)))
    }
}

protocol NowPlayingBackend: AnyObject {
    var onUpdate: ((NowPlaying.Snapshot) -> Void)? { get set }
    func start()
    func refresh()
    func send(_ command: NowPlaying.Command)
    func seek(to seconds: Double)
}

// MARK: - System Now Playing (macOS 13 – 15.3)

/// Talks to MediaRemote, the private framework behind Control Center's Now Playing.
final class MediaRemoteBackend: NowPlayingBackend {
    private typealias GetInfo = @convention(c) (DispatchQueue, @escaping @convention(block) (CFDictionary?) -> Void) -> Void
    private typealias GetIsPlaying = @convention(c) (DispatchQueue, @escaping @convention(block) (Bool) -> Void) -> Void
    private typealias GetPID = @convention(c) (DispatchQueue, @escaping @convention(block) (Int32) -> Void) -> Void
    private typealias Register = @convention(c) (DispatchQueue) -> Void
    private typealias SendCommand = @convention(c) (Int32, CFDictionary?) -> Bool
    private typealias SetElapsed = @convention(c) (Double) -> Void

    private let getInfo: GetInfo
    private let getIsPlaying: GetIsPlaying?
    private let getPID: GetPID?
    private let register: Register?
    private let sendCommand: SendCommand?
    private let setElapsed: SetElapsed?
    private var observers: [NSObjectProtocol] = []
    /// Counts refreshes, so an answer that arrives after a newer one is thrown away.
    private var generation = 0

    var onUpdate: ((NowPlaying.Snapshot) -> Void)?

    init?() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW) else { return nil }
        func symbol<T>(_ name: String, as _: T.Type) -> T? {
            dlsym(handle, name).map { unsafeBitCast($0, to: T.self) }
        }
        guard let info = symbol("MRMediaRemoteGetNowPlayingInfo", as: GetInfo.self) else { return nil }
        getInfo = info
        getIsPlaying = symbol("MRMediaRemoteGetNowPlayingApplicationIsPlaying", as: GetIsPlaying.self)
        getPID = symbol("MRMediaRemoteGetNowPlayingApplicationPID", as: GetPID.self)
        register = symbol("MRMediaRemoteRegisterForNowPlayingNotifications", as: Register.self)
        sendCommand = symbol("MRMediaRemoteSendCommand", as: SendCommand.self)
        setElapsed = symbol("MRMediaRemoteSetElapsedTime", as: SetElapsed.self)
    }

    func start() {
        register?(DispatchQueue.main)
        for name in ["kMRMediaRemoteNowPlayingInfoDidChangeNotification",
                     "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
                     "kMRMediaRemoteNowPlayingApplicationDidChangeNotification"] {
            observers.append(NotificationCenter.default.addObserver(forName: NSNotification.Name(name), object: nil, queue: .main) { [weak self] _ in
                self?.refresh()
            })
        }
        refresh()
    }

    func refresh() {
        generation += 1
        let current = generation
        getInfo(DispatchQueue.main) { [weak self] dict in
            guard let self, current == self.generation else { return }
            let info = (dict as NSDictionary?) as? [String: Any] ?? [:]
            var s = NowPlaying.Snapshot()
            s.title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? ""
            s.artist = info["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? ""
            s.album = info["kMRMediaRemoteNowPlayingInfoAlbum"] as? String ?? ""
            s.artworkData = info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
            s.duration = (info["kMRMediaRemoteNowPlayingInfoDuration"] as? NSNumber)?.doubleValue ?? 0
            s.elapsed = (info["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? NSNumber)?.doubleValue ?? 0
            s.timestamp = info["kMRMediaRemoteNowPlayingInfoTimestamp"] as? Date ?? Date()
            let rate = (info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? NSNumber)?.doubleValue ?? 0

            let finish: (Bool, Int32) -> Void = { playing, pid in
                // Several changes often arrive at once; only the newest answer counts.
                guard current == self.generation else { return }
                s.isPlaying = playing
                s.bundleIdentifier = pid > 0 ? NSRunningApplication(processIdentifier: pid)?.bundleIdentifier : nil
                self.onUpdate?(s)
            }
            let withPID: (Bool) -> Void = { playing in
                if let getPID = self.getPID {
                    getPID(DispatchQueue.main) { pid in finish(playing, pid) }
                } else {
                    finish(playing, 0)
                }
            }
            if let getIsPlaying = self.getIsPlaying {
                getIsPlaying(DispatchQueue.main) { playing in withPID(playing) }
            } else {
                withPID(rate > 0)
            }
        }
    }

    func send(_ command: NowPlaying.Command) {
        let code: Int32
        switch command {
        case .togglePlayPause: code = 2
        case .next: code = 4
        case .previous: code = 5
        }
        _ = sendCommand?(code, nil)
    }

    func seek(to seconds: Double) {
        setElapsed?(seconds)
    }
}

// MARK: - Music and Spotify via AppleScript (macOS 15.4 and later)

final class ScriptingBackend: NowPlayingBackend {
    private struct Player {
        let bundleIdentifier: String
        let name: String
        /// Spotify reports durations in milliseconds, Music in seconds.
        let durationDivisor: Double
    }

    private let players = [
        Player(bundleIdentifier: "com.spotify.client", name: "Spotify", durationDivisor: 1000),
        Player(bundleIdentifier: "com.apple.Music", name: "Music", durationDivisor: 1),
    ]
    private var timer: Timer?
    private var current: Player?
    private var lastTrackKey = ""
    private var lastArtwork: Data?

    var onUpdate: ((NowPlaying.Snapshot) -> Void)?

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.refresh() }
        refresh()
    }

    func refresh() {
        var best: (Player, NowPlaying.Snapshot)?
        for player in players where isRunning(player) {
            guard let snapshot = query(player) else { continue }
            if best == nil || (snapshot.isPlaying && !(best?.1.isPlaying ?? false)) { best = (player, snapshot) }
        }
        current = best?.0
        guard var snapshot = best?.1 else {
            onUpdate?(NowPlaying.Snapshot())
            return
        }
        let key = "\(snapshot.title)|\(snapshot.album)"
        if key != lastTrackKey {
            lastTrackKey = key
            lastArtwork = current?.name == "Music" ? musicArtwork() : nil
        }
        snapshot.artworkData = lastArtwork
        onUpdate?(snapshot)
    }

    func send(_ command: NowPlaying.Command) {
        guard let player = current ?? players.first(where: isRunning) else { return }
        let verb: String
        switch command {
        case .togglePlayPause: verb = "playpause"
        case .next: verb = "next track"
        case .previous: verb = "previous track"
        }
        run("tell application \"\(player.name)\" to \(verb)")
    }

    func seek(to seconds: Double) {
        guard let player = current else { return }
        run("tell application \"\(player.name)\" to set player position to \(String(format: "%.2f", seconds))")
    }

    private func isRunning(_ player: Player) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: player.bundleIdentifier).isEmpty
    }

    private func query(_ player: Player) -> NowPlaying.Snapshot? {
        let script = """
        tell application "\(player.name)"
            set s to player state as string
            if s is "stopped" then return "stopped"
            set sep to character id 30
            set t to current track
            return s & sep & (name of t) & sep & (artist of t) & sep & (album of t) & sep & ((duration of t) as string) & sep & (player position as string)
        end tell
        """
        guard let output = run(script)?.stringValue, output != "stopped" else { return nil }
        let parts = output.components(separatedBy: "\u{1E}")
        guard parts.count >= 6 else { return nil }
        func number(_ s: String) -> Double { Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }
        var s = NowPlaying.Snapshot()
        s.isPlaying = parts[0] == "playing"
        s.title = parts[1]
        s.artist = parts[2]
        s.album = parts[3]
        s.duration = number(parts[4]) / player.durationDivisor
        s.elapsed = number(parts[5])
        s.timestamp = Date()
        s.bundleIdentifier = player.bundleIdentifier
        return s
    }

    private func musicArtwork() -> Data? {
        run("tell application \"Music\" to get raw data of artwork 1 of current track")?.data
    }

    /// Compiled scripts, so the same AppleScript isn't compiled again every 1.5 seconds.
    private var compiled: [String: NSAppleScript] = [:]

    @discardableResult
    private func run(_ source: String) -> NSAppleEventDescriptor? {
        var error: NSDictionary?
        let script: NSAppleScript
        if let cached = compiled[source] {
            script = cached
        } else {
            guard let fresh = NSAppleScript(source: source), fresh.compileAndReturnError(&error) else { return nil }
            // Seek commands contain a position and change every time; only keep the ones that repeat.
            if !source.contains("player position to") { compiled[source] = fresh }
            script = fresh
        }
        return script.executeAndReturnError(&error)
    }
}
