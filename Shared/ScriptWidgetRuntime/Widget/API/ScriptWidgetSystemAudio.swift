//
//  ScriptWidgetSystemAudio.swift
//  ScriptWidget
//
//  Runtime 1.10 `$system.audioOutput()`: the current audio output device and
//  its volume, read-only.
//

import Foundation
#if os(macOS)
import AudioToolbox
import CoreAudio
#elseif os(iOS)
import AVFAudio
#endif

/// What `$system.audioOutput()` returns for one output device: exactly a
/// name, a kind, a volume and a mute state. Device UIDs, model identifiers and
/// addresses are never read into it.
struct ScriptWidgetAudioOutput: Equatable {
    let name: String
    let kind: String
    /// 0…1, or nil when the device has no volume the system reports.
    let volume: Double?
    /// Nil when the system does not say.
    let muted: Bool?

    var dictionary: [String: Any] {
        ["name": name, "kind": kind, "volume": volume.map { $0 as Any } ?? NSNull(), "muted": muted.map { $0 as Any } ?? NSNull()]
    }
}

/// Reads the current output device. Nothing is changed, logged or kept.
///
/// - Mac: CoreAudio's default output device (the one System Settings > Sound
///   shows), its name, transport type, virtual main volume and mute. Reading
///   these properties needs no entitlement, so the sandboxed widget extension
///   can read them.
/// - iPhone and iPad: the first output of `AVAudioSession.currentRoute` and
///   `outputVolume`. The session is never activated, so a widget does not
///   interrupt what is playing. iOS has no public mute state for the ring
///   switch, so `muted` is always nil there.
enum ScriptWidgetSystemAudio {
    static let kinds = ["speaker", "headphones", "bluetooth", "usb", "hdmi", "airplay", "other"]
    static let maximumNameCharacters = 64

#if os(macOS) || os(iOS)
    static let isSupported = true
#else
    static let isSupported = false
#endif

    enum ReadError: Error { case unavailable }

    /// The current output, nil when there is no output device, or `ReadError` when the system does not answer.
    static func current() throws -> ScriptWidgetAudioOutput? {
#if os(macOS)
        return try currentMac()
#elseif os(iOS)
        return currentRoute()
#else
        throw ReadError.unavailable
#endif
    }

    // MARK: - Pure rules

    /// The name without control or format characters, trimmed, at most 64
    /// Unicode scalars (what the Web preview and the other hosts count); the
    /// kind's own name when nothing is left.
    static func name(_ raw: String?, kind: String) -> String {
        let scalars = (raw ?? "").unicodeScalars.filter { !($0.properties.generalCategory == .control || $0.properties.generalCategory == .format) }
        var cleaned = String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.unicodeScalars.count > maximumNameCharacters {
            cleaned = String(String.UnicodeScalarView(cleaned.unicodeScalars.prefix(maximumNameCharacters))).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return cleaned.isEmpty ? fallbackName(kind) : cleaned
    }

    static func fallbackName(_ kind: String) -> String {
        switch kind {
        case "speaker": "Speaker"
        case "headphones": "Headphones"
        case "bluetooth": "Bluetooth Audio"
        case "usb": "USB Audio"
        case "hdmi": "Display Audio"
        case "airplay": "AirPlay"
        default: "Audio Output"
        }
    }

    /// A level as 0…1 rounded to hundredths; nil when unknown or not a number.
    static func level(_ value: Double?) -> Double? {
        guard let value, value.isFinite else { return nil }
        return (min(1, max(0, value)) * 100).rounded() / 100
    }

    /// The kind from a CoreAudio transport type (a four-character code) and,
    /// for the built-in device, its data source ('hdpn' headphones, 'ispk' speakers).
    static func kind(transport: UInt32, dataSource: UInt32?) -> String {
        switch fourCharacterCode(transport) {
        case "bltn": return dataSource.map(fourCharacterCode) == "hdpn" ? "headphones" : "speaker"
        case "blue", "blea": return "bluetooth"
        case "usb ": return "usb"
        case "hdmi", "dprt": return "hdmi"
        case "airp": return "airplay"
        default: return "other"
        }
    }

#if os(iOS)
    /// The kind from an audio route's port type. The system's constants are
    /// compared, not their raw strings, which differ from the constants' names.
    static func kind(portType: AVAudioSession.Port) -> String {
        switch portType {
        case .builtInSpeaker, .builtInReceiver: return "speaker"
        case .headphones: return "headphones"
        case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP: return "bluetooth"
        case .usbAudio: return "usb"
        case .HDMI, .displayPort: return "hdmi"
        case .airPlay: return "airplay"
        default: return "other"
        }
    }
#endif

    static func fourCharacterCode(_ value: UInt32) -> String {
        String(bytes: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: value >> $0) }, encoding: .macOSRoman) ?? ""
    }

#if os(macOS)
    // MARK: - Mac

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                                _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    /// A fixed-size property, or nil when the object does not have it or does not answer.
    private static func read<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                                _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain, as initial: T) -> T? {
        var propertyAddress = address(selector, scope, element)
        guard AudioObjectHasProperty(object, &propertyAddress) else { return nil }
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(object, &propertyAddress, 0, nil, &size, $0) }
        return status == noErr && size == UInt32(MemoryLayout<T>.size) ? value : nil
    }

    private static func currentMac() throws -> ScriptWidgetAudioOutput? {
        var defaultDevice = address(kAudioHardwarePropertyDefaultOutputDevice)
        var device = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &defaultDevice, 0, nil, &size, &device) == noErr else { throw ReadError.unavailable }
        guard device != kAudioObjectUnknown else { return nil }

        let output = kAudioDevicePropertyScopeOutput
        let transport = read(device, kAudioDevicePropertyTransportType, as: UInt32(0)) ?? 0
        let dataSource = read(device, kAudioDevicePropertyDataSource, output, as: UInt32(0))
        let outputKind = kind(transport: transport, dataSource: dataSource)

        var nameAddress = address(kAudioObjectPropertyName)
        var rawName: Unmanaged<CFString>?
        var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let nameStatus = withUnsafeMutablePointer(to: &rawName) { AudioObjectGetPropertyData(device, &nameAddress, 0, nil, &nameSize, $0) }
        let deviceName = nameStatus == noErr ? rawName?.takeRetainedValue() as String? : nil

        return ScriptWidgetAudioOutput(name: name(deviceName, kind: outputKind), kind: outputKind, volume: level(volume(of: device)), muted: muted(device))
    }

    /// The volume System Settings shows: the virtual main volume, else the
    /// main element's scalar, else the mean of the first two channels. The
    /// virtual main volume is an ordinary device property since macOS 10.11, so
    /// it is read like the others rather than through AudioHardwareService.
    private static func volume(of device: AudioDeviceID) -> Double? {
        if let value = read(device, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput, as: Float32(0)) { return Double(value) }
        if let value = read(device, kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyScopeOutput, as: Float32(0)) { return Double(value) }
        let channels = [1, 2].compactMap { read(device, kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyScopeOutput, AudioObjectPropertyElement($0), as: Float32(0)) }
        return channels.isEmpty ? nil : Double(channels.reduce(0, +)) / Double(channels.count)
    }

    private static func muted(_ device: AudioDeviceID) -> Bool? {
        read(device, kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput, as: UInt32(0)).map { $0 != 0 }
    }
#elseif os(iOS)
    // MARK: - iPhone and iPad

    private static func currentRoute() -> ScriptWidgetAudioOutput? {
        let session = AVAudioSession.sharedInstance()
        guard let port = session.currentRoute.outputs.first else { return nil }
        let outputKind = kind(portType: port.portType)
        return ScriptWidgetAudioOutput(name: name(port.portName, kind: outputKind), kind: outputKind, volume: level(Double(session.outputVolume)), muted: nil)
    }
#endif
}
