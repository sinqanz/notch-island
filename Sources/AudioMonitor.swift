import AudioToolbox
import CoreAudio
import Foundation

/// Watches the Mac's sound output: which device plays, and its volume.
final class AudioMonitor {
    struct Output: Equatable {
        var name: String
        /// Headphones, a headset or another device you connect yourself, rather than the Mac's own speakers or a display.
        var isPersonal: Bool
        var symbol: String
    }

    /// A new output became the one that plays, like AirPods connecting.
    var onOutputChange: ((Output) -> Void)?
    /// The volume (0…1) or mute changed.
    var onVolumeChange: ((Float, Bool) -> Void)?

    private var device = AudioObjectID(kAudioObjectUnknown)
    private var deviceListener: AudioObjectPropertyListenerBlock?
    private var volumeListener: AudioObjectPropertyListenerBlock?
    private var lastVolume: (Float, Bool)?

    func start() {
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.defaultDeviceChanged(announce: true) }
        deviceListener = listener
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, listener)
        defaultDeviceChanged(announce: false)
    }

    deinit {
        stopWatchingVolume()
        if let deviceListener {
            var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, deviceListener)
        }
    }

    private func defaultDeviceChanged(announce: Bool) {
        var id = AudioObjectID(kAudioObjectUnknown)
        guard Self.get(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, &id),
              id != device else { return }
        stopWatchingVolume()
        device = id
        lastVolume = volume()
        watchVolume()
        if announce, let output = Self.output(id), output.isPersonal { onOutputChange?(output) }
    }

    // MARK: Volume

    private func watchVolume() {
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.volumeChanged() }
        volumeListener = listener
        for selector in [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute] {
            var address = Self.address(selector, kAudioDevicePropertyScopeOutput)
            AudioObjectAddPropertyListenerBlock(device, &address, .main, listener)
        }
    }

    private func stopWatchingVolume() {
        guard let volumeListener, device != kAudioObjectUnknown else { return }
        for selector in [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute] {
            var address = Self.address(selector, kAudioDevicePropertyScopeOutput)
            AudioObjectRemovePropertyListenerBlock(device, &address, .main, volumeListener)
        }
        self.volumeListener = nil
    }

    private func volumeChanged() {
        guard let now = volume() else { return }
        // macOS reports the same value more than once; only real changes count.
        if let last = lastVolume, abs(last.0 - now.0) < 0.001, last.1 == now.1 { return }
        lastVolume = now
        onVolumeChange?(now.0, now.1)
    }

    private func volume() -> (Float, Bool)? {
        var level: Float32 = 0, muted: UInt32 = 0
        guard Self.get(device, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput, &level) else { return nil }
        _ = Self.get(device, kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput, &muted)
        return (level, muted != 0)
    }

    // MARK: Devices

    /// The output's name, whether it's personal (headphones and the like), and a symbol for it.
    static func output(_ id: AudioObjectID) -> Output? {
        var name = "" as CFString, transport: UInt32 = 0, source: UInt32 = 0
        guard get(id, kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal, &name) else { return nil }
        _ = get(id, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, &transport)
        _ = get(id, kAudioDevicePropertyDataSource, kAudioDevicePropertyScopeOutput, &source)
        return describe(name: name as String, transport: transport, dataSource: source)
    }

    /// Kept apart from Core Audio so it can be checked with made-up devices.
    static func describe(name: String, transport: UInt32, dataSource: UInt32) -> Output {
        let wiredHeadphones = transport == kAudioDeviceTransportTypeBuiltIn && dataSource == 0x6864_706E   // "hdpn"
        let personal = wiredHeadphones || [kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE, kAudioDeviceTransportTypeUSB].contains(transport)
        let lower = name.lowercased()
        let symbol: String
        if wiredHeadphones { symbol = "headphones" }   // macOS calls the jack "… Speakers", so decide this first
        else if lower.contains("airpods max") { symbol = "airpodsmax" }
        else if lower.contains("airpods pro") { symbol = "airpodspro" }
        else if lower.contains("airpods") { symbol = "airpods" }
        else if lower.contains("speaker") || lower.contains("boom") { symbol = "hifispeaker.fill" }
        else { symbol = "headphones" }
        return Output(name: wiredHeadphones ? "Headphones" : name, isPersonal: personal, symbol: symbol)
    }

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func get<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope, _ value: inout T) -> Bool {
        var address = address(selector, scope)
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr
    }
}
