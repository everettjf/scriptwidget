import AudioToolbox
import CoreAudio
import Foundation
import Observation

/// One output device as the Audio Output page lists it. The device UID is never read.
struct DesktopAudioDevice: Identifiable, Equatable {
    let id: AudioDeviceID
    let name: String
    /// One of `ScriptWidgetSystemAudio.kinds`.
    let kind: String

    var symbol: String {
        switch kind {
        case "headphones": "headphones"
        case "bluetooth": "airpodspro"
        case "usb": "cable.connector"
        case "hdmi": "tv"
        case "airplay": "airplayaudio"
        case "speaker": "speaker.wave.2"
        default: "hifispeaker"
        }
    }
}

/// The volume and mute state of one device, and which of them can be changed.
struct DesktopAudioLevel: Equatable {
    var volume: Double?
    var volumeSettable = false
    var muted: Bool?
    var muteSettable = false
}

/// CoreAudio reads and writes for the Audio Output page. Every call is on the
/// system object or a device the system listed; nothing is logged or saved.
enum DesktopAudioHardware {
    static let output = kAudioDevicePropertyScopeOutput

    static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                        _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    static func has(_ object: AudioObjectID, _ propertyAddress: AudioObjectPropertyAddress) -> Bool {
        var propertyAddress = propertyAddress
        return AudioObjectHasProperty(object, &propertyAddress)
    }

    static func settable(_ object: AudioObjectID, _ propertyAddress: AudioObjectPropertyAddress) -> Bool {
        var propertyAddress = propertyAddress
        guard AudioObjectHasProperty(object, &propertyAddress) else { return false }
        var settable: DarwinBoolean = false
        return AudioObjectIsPropertySettable(object, &propertyAddress, &settable) == noErr && settable.boolValue
    }

    static func read<T>(_ object: AudioObjectID, _ propertyAddress: AudioObjectPropertyAddress, as initial: T) -> T? {
        var propertyAddress = propertyAddress
        guard AudioObjectHasProperty(object, &propertyAddress) else { return nil }
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(object, &propertyAddress, 0, nil, &size, $0) }
        return status == noErr && size == UInt32(MemoryLayout<T>.size) ? value : nil
    }

    @discardableResult
    static func write<T>(_ object: AudioObjectID, _ propertyAddress: AudioObjectPropertyAddress, _ value: T) -> Bool {
        var propertyAddress = propertyAddress
        var value = value
        let size = UInt32(MemoryLayout<T>.size)
        return withUnsafeMutablePointer(to: &value) { AudioObjectSetPropertyData(object, &propertyAddress, 0, nil, size, $0) } == noErr
    }

    static func defaultOutput() -> AudioDeviceID? {
        let device = read(AudioObjectID(kAudioObjectSystemObject), address(kAudioHardwarePropertyDefaultOutputDevice), as: AudioDeviceID(kAudioObjectUnknown))
        return device == kAudioObjectUnknown ? nil : device
    }

    /// Output devices that can be the default output, sorted by name. At most 64.
    static func outputDevices() -> [DesktopAudioDevice] {
        var devicesAddress = address(kAudioHardwarePropertyDevices)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &devicesAddress, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: min(Int(size) / MemoryLayout<AudioDeviceID>.size, 256))
        size = UInt32(ids.count * MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &devicesAddress, 0, nil, &size, &ids) == noErr else { return [] }
        ids = Array(ids.prefix(Int(size) / MemoryLayout<AudioDeviceID>.size))
        let devices = ids.compactMap { id -> DesktopAudioDevice? in
            guard hasOutputStreams(id),
                  read(id, address(kAudioDevicePropertyDeviceCanBeDefaultDevice, output), as: UInt32(0)) ?? 0 != 0 else { return nil }
            return device(id)
        }
        return Array(devices.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }.prefix(64))
    }

    static func hasOutputStreams(_ id: AudioDeviceID) -> Bool {
        var streams = address(kAudioDevicePropertyStreams, output)
        var size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &size) == noErr && size > 0
    }

    static func device(_ id: AudioDeviceID) -> DesktopAudioDevice {
        let transport = read(id, address(kAudioDevicePropertyTransportType), as: UInt32(0)) ?? 0
        let dataSource = read(id, address(kAudioDevicePropertyDataSource, output), as: UInt32(0))
        let kind = ScriptWidgetSystemAudio.kind(transport: transport, dataSource: dataSource)
        var nameAddress = address(kAudioObjectPropertyName)
        var rawName: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &rawName) { AudioObjectGetPropertyData(id, &nameAddress, 0, nil, &size, $0) }
        let name = status == noErr ? rawName?.takeRetainedValue() as String? : nil
        return DesktopAudioDevice(id: id, name: ScriptWidgetSystemAudio.name(name, kind: kind), kind: kind)
    }

    // The volume System Settings shows is the virtual main volume. Devices without
    // one may still have a main-element scalar, or only per-channel scalars.
    static let virtualMainVolume = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, output)
    static let mainVolume = address(kAudioDevicePropertyVolumeScalar, output)
    static let channelVolumes = [1, 2].map { address(kAudioDevicePropertyVolumeScalar, output, AudioObjectPropertyElement($0)) }
    static let mute = address(kAudioDevicePropertyMute, output)

    static func level(of id: AudioDeviceID) -> DesktopAudioLevel {
        var level = DesktopAudioLevel()
        if let value = read(id, virtualMainVolume, as: Float32(0)) {
            level.volume = Double(value)
            level.volumeSettable = settable(id, virtualMainVolume)
        } else if let value = read(id, mainVolume, as: Float32(0)) {
            level.volume = Double(value)
            level.volumeSettable = settable(id, mainVolume)
        } else {
            let channels = channelVolumes.compactMap { read(id, $0, as: Float32(0)) }
            if !channels.isEmpty {
                level.volume = Double(channels.reduce(0, +)) / Double(channels.count)
                level.volumeSettable = channelVolumes.contains { settable(id, $0) }
            }
        }
        level.volume = ScriptWidgetSystemAudio.level(level.volume)
        level.muted = read(id, mute, as: UInt32(0)).map { $0 != 0 }
        level.muteSettable = settable(id, mute)
        return level
    }

    static func setVolume(_ value: Double, of id: AudioDeviceID) -> Bool {
        let scalar = Float32(min(1, max(0, value.isFinite ? value : 0)))
        if settable(id, virtualMainVolume) { return write(id, virtualMainVolume, scalar) }
        if settable(id, mainVolume) { return write(id, mainVolume, scalar) }
        let channels = channelVolumes.filter { settable(id, $0) }
        return !channels.isEmpty && channels.allSatisfy { write(id, $0, scalar) }
    }

    static func setMuted(_ muted: Bool, of id: AudioDeviceID) -> Bool {
        settable(id, mute) && write(id, mute, UInt32(muted ? 1 : 0))
    }

    static func setDefaultOutput(_ id: AudioDeviceID) -> Bool {
        let system = AudioObjectID(kAudioObjectSystemObject)
        let defaultAddress = address(kAudioHardwarePropertyDefaultOutputDevice)
        return settable(system, defaultAddress) && write(system, defaultAddress, id) && defaultOutput() == id
    }
}

/// Property listeners that are removed together, and at the latest when this goes away.
final class DesktopAudioListeners {
    private var entries: [(AudioObjectID, AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []
    private(set) var object: AudioObjectID?

    var isEmpty: Bool { entries.isEmpty }

    /// Listens on the main queue; false when the object does not have the property.
    @discardableResult
    func add(_ object: AudioObjectID, _ propertyAddress: AudioObjectPropertyAddress, _ block: @escaping AudioObjectPropertyListenerBlock) -> Bool {
        var listened = propertyAddress
        guard AudioObjectHasProperty(object, &listened),
              AudioObjectAddPropertyListenerBlock(object, &listened, .main, block) == noErr else { return false }
        self.object = object
        entries.append((object, propertyAddress, block))
        return true
    }

    func removeAll() {
        for (object, propertyAddress, block) in entries {
            var removed = propertyAddress
            AudioObjectRemovePropertyListenerBlock(object, &removed, .main, block)
        }
        entries = []
        object = nil
    }

    deinit { removeAll() }
}

/// The live state of the Audio Output page. Listens to CoreAudio while the page
/// is visible and stops listening when it goes away.
@MainActor @Observable
final class DesktopAudioOutputModel {
    private(set) var devices: [DesktopAudioDevice] = []
    private(set) var defaultID: AudioDeviceID?
    private(set) var level = DesktopAudioLevel()
    private(set) var isListening = false
    var error: String?

    @ObservationIgnored private let systemListeners = DesktopAudioListeners()
    @ObservationIgnored private let deviceListeners = DesktopAudioListeners()

    var defaultDevice: DesktopAudioDevice? { devices.first { $0.id == defaultID } }

    func start() {
        guard !isListening else { return }
        isListening = true
        let system = AudioObjectID(kAudioObjectSystemObject)
        for selector in [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultOutputDevice] {
            systemListeners.add(system, DesktopAudioHardware.address(selector), listener { $0.refresh() })
        }
        refresh()
    }

    func stop() {
        systemListeners.removeAll()
        deviceListeners.removeAll()
        isListening = false
    }

    func refresh() {
        devices = DesktopAudioHardware.outputDevices()
        let current = DesktopAudioHardware.defaultOutput()
        if isListening, current != deviceListeners.object {
            deviceListeners.removeAll()
            if let current { listen(to: current) }
        }
        defaultID = current
        refreshLevel()
    }

    func refreshLevel() {
        level = defaultID.map(DesktopAudioHardware.level(of:)) ?? DesktopAudioLevel()
    }

    func makeDefault(_ device: DesktopAudioDevice) {
        error = DesktopAudioHardware.setDefaultOutput(device.id) ? nil : "Couldn’t switch the output to \(device.name)."
        refresh()
    }

    func setVolume(_ value: Double) {
        guard let defaultID else { return }
        if DesktopAudioHardware.setVolume(value, of: defaultID) {
            level.volume = ScriptWidgetSystemAudio.level(value)
            error = nil
        } else {
            error = "Couldn’t change the volume."
        }
    }

    func setMuted(_ muted: Bool) {
        guard let defaultID else { return }
        if DesktopAudioHardware.setMuted(muted, of: defaultID) {
            level.muted = muted
            error = nil
        } else {
            error = "Couldn’t change the mute state."
        }
    }

    private func listener(_ action: @escaping @MainActor (DesktopAudioOutputModel) -> Void) -> AudioObjectPropertyListenerBlock {
        // The blocks run on the main queue, which is where this model lives.
        { [weak self] _, _ in
            MainActor.assumeIsolated {
                if let self { action(self) }
            }
        }
    }

    private func listen(to device: AudioDeviceID) {
        let dataSource = DesktopAudioHardware.address(kAudioDevicePropertyDataSource, DesktopAudioHardware.output)
        for propertyAddress in [DesktopAudioHardware.virtualMainVolume, DesktopAudioHardware.mainVolume, DesktopAudioHardware.mute]
            + DesktopAudioHardware.channelVolumes {
            deviceListeners.add(device, propertyAddress, listener { $0.refreshLevel() })
        }
        // A new data source (the headphone jack) changes the device's kind as well as its level.
        deviceListeners.add(device, dataSource, listener { $0.refresh() })
    }
}
