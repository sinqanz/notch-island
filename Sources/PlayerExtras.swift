import AppKit
import Combine
import CoreAudio
import IOKit.ps

// MARK: - The star

/// The star in the player: adds the song playing in Apple Music to your favorites (called "loved"
/// before macOS 14). Spotify doesn't let other apps do this, so the star only shows while Music plays.
final class MusicFavorite: ObservableObject {
    @Published private(set) var isFavorite = false

    static let musicID = "com.apple.Music"

    private let player: NowPlaying
    private var trackKey = ""
    private var cancellables = Set<AnyCancellable>()

    init(player: NowPlaying) {
        self.player = player
        // objectWillChange comes before the change, so look once the change has landed.
        player.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.trackMayHaveChanged() }
            .store(in: &cancellables)
    }

    /// Music is the app playing, so the star can show.
    var isAvailable: Bool { player.appBundleIdentifier == Self.musicID && player.hasSession }

    func toggle() {
        guard isAvailable, Self.musicIsRunning else { return }
        let wanted = !isFavorite
        isFavorite = wanted   // answer the click right away; Music confirms below
        // The first time, macOS asks whether Notch Island may control Music.
        if let result = Self.script(set: wanted) {
            isFavorite = result.booleanValue
        } else {
            isFavorite = !wanted
        }
    }

    private func trackMayHaveChanged() {
        let key = isAvailable ? "\(player.title)|\(player.artist)" : ""
        guard key != trackKey else { return }
        trackKey = key
        isFavorite = false
        // Only read the star when Notch Island may already talk to Music,
        // so playing a song never brings up a permission prompt by itself.
        guard !key.isEmpty, Self.musicIsRunning, Self.mayControlMusic(), let state = Self.script(set: nil) else { return }
        isFavorite = state.booleanValue
    }

    private static var musicIsRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: musicID).isEmpty
    }

    /// Whether macOS already allows Notch Island to control Music, without asking.
    private static func mayControlMusic() -> Bool {
        var target = AEAddressDesc()
        let id = Array(musicID.utf8)
        guard AECreateDesc(typeApplicationBundleID, id, id.count, &target) == noErr else { return false }
        defer { AEDisposeDesc(&target) }
        return AEDeterminePermissionToAutomateTarget(&target, typeWildCard, typeWildCard, false) == noErr
    }

    /// Reads the star of the current track (`set: nil`) or sets it, and returns what Music reports.
    /// «class pLov» is the code behind "loved" in Music on macOS 13 and "favorited" from macOS 14 on.
    private static func script(set value: Bool?) -> NSAppleEventDescriptor? {
        let property = "«class pLov» of current track"
        let body = value.map { "set \(property) to \($0)\nreturn \(property)" } ?? "return \(property)"
        var error: NSDictionary?
        let source = "tell application id \"\(musicID)\"\n\(body)\nend tell"
        guard let script = NSAppleScript(source: source) else { return nil }
        let result = script.executeAndReturnError(&error)
        return error == nil ? result : nil
    }
}

// MARK: - Where the sound plays

/// The speakers, headphones and AirPlay devices the Mac can play through, and which one it uses,
/// like the sound menu in Control Center.
final class OutputDevices: ObservableObject {
    struct Device: Identifiable, Equatable {
        let deviceID: AudioDeviceID
        /// An AirPlay receiver: macOS lists them all as sources of one AirPlay device.
        let source: UInt32?
        let name: String
        let symbol: String
        var id: String { "\(deviceID)-\(source ?? 0)" }
    }

    @Published private(set) var devices: [Device] = []
    @Published private(set) var selectedID = ""

    var selected: Device? { devices.first { $0.id == selectedID } }

    private var listeners: [(AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []

    func start() {
        reload()
        for selector in [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultOutputDevice] {
            var address = Self.address(selector, kAudioObjectPropertyScopeGlobal)
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.reload() }
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, block)
            listeners.append((address, block))
        }
    }

    deinit {
        for (address, block) in listeners {
            var address = address
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, block)
        }
    }

    func select(_ device: Device) {
        if var source = device.source {
            var address = Self.address(kAudioDevicePropertyDataSource, kAudioObjectPropertyScopeOutput)
            AudioObjectSetPropertyData(device.deviceID, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &source)
        }
        var id = device.deviceID
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
        AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &id)
        reload()
    }

    /// Reads the list again; also when the island opens, since plugging into the headphone jack changes no device.
    func reload() {
        var current = AudioDeviceID(0)
        _ = Self.get(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, &current)
        var list: [Device] = []
        var selected = ""
        for id in Self.deviceIDs() where Self.hasOutput(id) && !Self.isHidden(id) {
            guard let name = Self.string(id, kAudioObjectPropertyName) else { continue }
            var transport: UInt32 = 0
            _ = Self.get(id, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, &transport)
            var source: UInt32 = 0
            let hasSource = Self.get(id, kAudioDevicePropertyDataSource, kAudioObjectPropertyScopeOutput, &source)

            if transport == kAudioDeviceTransportTypeAirPlay {
                // One entry per AirPlay receiver nearby.
                for receiver in Self.sources(id) {
                    let device = Device(deviceID: id, source: receiver, name: Self.sourceName(id, receiver) ?? name, symbol: "airplayaudio")
                    list.append(device)
                    if id == current, hasSource, receiver == source { selected = device.id }
                }
                continue
            }
            // The built-in output is called by what plays now: "MacBook Pro Speakers" or "Headphones".
            let shown = (transport == kAudioDeviceTransportTypeBuiltIn && hasSource ? Self.sourceName(id, source) : nil) ?? name
            let device = Device(deviceID: id, source: nil, name: shown, symbol: Self.symbol(name: shown, transport: transport, source: hasSource ? source : 0))
            list.append(device)
            if id == current { selected = device.id }
        }
        if list != devices { devices = list }
        if selected != selectedID { selectedID = selected }
    }

    static func symbol(name: String, transport: UInt32, source: UInt32) -> String {
        switch transport {
        case kAudioDeviceTransportTypeBuiltIn:
            if source == 0x6864_706E { return "headphones" }   // "hdpn": the headphone jack
            return isLaptop ? "laptopcomputer" : "desktopcomputer"
        case kAudioDeviceTransportTypeAirPlay:
            return "airplayaudio"
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort, kAudioDeviceTransportTypeThunderbolt:
            return "tv"
        case kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate:
            return "waveform"
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE, kAudioDeviceTransportTypeUSB:
            return AudioMonitor.describe(name: name, transport: transport, dataSource: source).symbol
        default:
            return "hifispeaker"
        }
    }

    /// A Mac with a battery is a laptop, so its own speakers get a laptop symbol.
    static let isLaptop: Bool = {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return false }
        return list.contains { source in
            let d = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any]
            return d?[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
        }
    }()

    // MARK: Core Audio

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func get<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope, _ value: inout T) -> Bool {
        var address = address(selector, scope)
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr
    }

    private static func array<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope, of _: T.Type) -> [T] {
        var address = address(selector, scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        let count = Int(size) / MemoryLayout<T>.stride
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<T>.alignment)
        defer { buffer.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, buffer) == noErr else { return [] }
        return Array(UnsafeBufferPointer(start: buffer.bindMemory(to: T.self, capacity: count), count: count))
    }

    private static func deviceIDs() -> [AudioDeviceID] {
        array(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal, of: AudioDeviceID.self)
    }

    private static func hasOutput(_ id: AudioDeviceID) -> Bool {
        var address = address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput)
        var size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr && size > 0
    }

    private static func isHidden(_ id: AudioDeviceID) -> Bool {
        var hidden: UInt32 = 0
        return get(id, kAudioDevicePropertyIsHidden, kAudioObjectPropertyScopeGlobal, &hidden) && hidden != 0
    }

    private static func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var value: Unmanaged<CFString>?
        guard get(id, selector, kAudioObjectPropertyScopeGlobal, &value), let value else { return nil }
        return value.takeRetainedValue() as String
    }

    private static func sources(_ id: AudioDeviceID) -> [UInt32] {
        array(id, kAudioDevicePropertyDataSources, kAudioObjectPropertyScopeOutput, of: UInt32.self)
    }

    private static func sourceName(_ id: AudioDeviceID, _ source: UInt32) -> String? {
        var source = source
        var name: Unmanaged<CFString>?
        var address = address(kAudioDevicePropertyDataSourceNameForIDCFString, kAudioObjectPropertyScopeOutput)
        var size = UInt32(MemoryLayout<AudioValueTranslation>.size)
        let status = withUnsafeMutablePointer(to: &source) { input in
            withUnsafeMutablePointer(to: &name) { output in
                var translation = AudioValueTranslation(mInputData: input, mInputDataSize: UInt32(MemoryLayout<UInt32>.size),
                                                        mOutputData: output, mOutputDataSize: UInt32(MemoryLayout<Unmanaged<CFString>?>.size))
                return AudioObjectGetPropertyData(id, &address, 0, nil, &size, &translation)
            }
        }
        guard status == noErr, let name else { return nil }
        return name.takeRetainedValue() as String
    }
}
