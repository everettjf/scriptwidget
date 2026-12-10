//
//  ScriptWidgetRuntimeSystem.swift
//  ScriptWidget
//
//  Created by ScriptWidget contributors.
//

import Foundation
import JavaScriptCore
import Darwin

#if os(iOS)
import UIKit
#endif

@objc protocol ScriptWidgetRuntimeSystemExports: JSExport {
    static func appInfo() -> [AnyHashable: Any]!
    static func locale() -> String
    static func preferredLanguages() -> [String]
    static func timeZone() -> [AnyHashable: Any]!
    static func is24HourClock() -> Bool
    static func calendarInfo() -> [AnyHashable: Any]!
    static func systemUptime() -> Double
    static func memory() -> [AnyHashable: Any]!
    static func thermalState() -> String
    static func lowPowerMode() -> Bool
    static func brightness() -> Double
    static func reduceMotionEnabled() -> Bool
    static func platform() -> String
    static func hostName() -> String
    static func processName() -> String
    static func osVersionString() -> String
    static func processorCount() -> Int
    static func activeProcessorCount() -> Int
    static func cpuUsage() -> Double
    static func networkThroughput() -> [AnyHashable: Any]!
    static func audioOutput() -> Any!
    static func supports(_ name: String) -> Bool
}

@objc public class ScriptWidgetRuntimeSystem: NSObject, ScriptWidgetRuntimeSystemExports {
    static func appInfo() -> [AnyHashable: Any]! {
        let bundle = Bundle.main
        let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        let bundleName = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return [
            "name": displayName ?? bundleName ?? "",
            "bundleId": bundle.bundleIdentifier ?? "",
            "version": version,
            "build": build
        ]
    }

    static func locale() -> String {
        return Locale.current.identifier
    }

    static func preferredLanguages() -> [String] {
        return Locale.preferredLanguages
    }

    static func timeZone() -> [AnyHashable: Any]! {
        let tz = TimeZone.current
        return [
            "identifier": tz.identifier,
            "abbreviation": tz.abbreviation() ?? "",
            "offsetSeconds": tz.secondsFromGMT()
        ]
    }

    static func is24HourClock() -> Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: Locale.current) ?? ""
        return !format.contains("a")
    }

    static func calendarInfo() -> [AnyHashable: Any]! {
        let calendar = Calendar.current
        return [
            "identifier": String(describing: calendar.identifier),
            "firstWeekday": calendar.firstWeekday,
            "minimumDaysInFirstWeek": calendar.minimumDaysInFirstWeek
        ]
    }

    static func systemUptime() -> Double {
        return ProcessInfo.processInfo.systemUptime
    }

    static func memory() -> [AnyHashable: Any]! {
        return [
            "physical": Int64(ProcessInfo.processInfo.physicalMemory)
        ]
    }

    static func thermalState() -> String {
        if #available(iOS 11.0, macOS 10.10, *) {
            switch ProcessInfo.processInfo.thermalState {
            case .nominal:
                return "nominal"
            case .fair:
                return "fair"
            case .serious:
                return "serious"
            case .critical:
                return "critical"
            @unknown default:
                return "unknown"
            }
        }
        return "unknown"
    }

    static func lowPowerMode() -> Bool {
        if #available(iOS 9.0, macOS 12.0, *) {
            return ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        return false
    }

    static func brightness() -> Double {
#if os(iOS)
        return Double(UIScreen.main.brightness)
#else
        return -1
#endif
    }

    static func reduceMotionEnabled() -> Bool {
#if os(iOS)
        return UIAccessibility.isReduceMotionEnabled
#else
        return false
#endif
    }

    static func platform() -> String {
#if os(macOS)
        return "macos"
#else
        return "ios"
#endif
    }

    static func hostName() -> String {
#if os(macOS)
        return Host.current().localizedName ?? ""
#else
        return UIDevice.current.name
#endif
    }

    static func processName() -> String {
        return ProcessInfo.processInfo.processName
    }

    static func osVersionString() -> String {
        return ProcessInfo.processInfo.operatingSystemVersionString
    }

    static func processorCount() -> Int {
        return ProcessInfo.processInfo.processorCount
    }

    static func activeProcessorCount() -> Int {
        return ProcessInfo.processInfo.activeProcessorCount
    }

    // MARK: - Runtime 1.8: CPU usage and network throughput

    /// Whole-machine CPU busy share, 0…1, over a short window. Mac only.
    static func cpuUsage() -> Double {
        guard let value = ScriptWidgetSystemMetrics.shared.cpuUsage() else {
            throwUnavailable("$system.cpuUsage", measuring: "CPU usage")
            return 0
        }
        return value
    }

    /// Bytes per second received and sent over non-loopback interfaces, over a short window. Mac only.
    static func networkThroughput() -> [AnyHashable: Any]! {
        guard let value = ScriptWidgetSystemMetrics.shared.networkThroughput() else {
            throwUnavailable("$system.networkThroughput", measuring: "Network throughput")
            return nil
        }
        return ["receivedBytesPerSecond": value.received, "sentBytesPerSecond": value.sent]
    }

    // MARK: - Runtime 1.10: audio output

    /// The current output device as {name, kind, volume, muted}, or null when
    /// there is none. Read-only; see `ScriptWidgetSystemAudio`.
    static func audioOutput() -> Any! {
        guard ScriptWidgetSystemAudio.isSupported else {
            throwMessage("[unsupported_platform] $system.audioOutput is not supported on this platform in this release")
            return NSNull()
        }
        do {
            return try ScriptWidgetSystemAudio.current()?.dictionary ?? NSNull()
        } catch {
            throwMessage("[unavailable] The audio output could not be read")
            return NSNull()
        }
    }

    /// Whether `name` ("cpuUsage", "networkThroughput" or "audioOutput") can be answered here.
    static func supports(_ name: String) -> Bool {
        if name == "audioOutput" { return ScriptWidgetSystemAudio.isSupported }
        return ScriptWidgetSystemMetrics.isSupported && ["cpuUsage", "networkThroughput"].contains(name)
    }

    private static func throwMessage(_ message: String) {
        JSContext.current()?.exception = JSValue(newErrorFromMessage: message, in: JSContext.current())
    }

    private static func throwUnavailable(_ api: String, measuring what: String) {
        let message = ScriptWidgetSystemMetrics.isSupported
            ? "[unavailable] \(what) could not be measured"
            : "[unsupported_platform] \(api) is not supported on iPhone and iPad in this release"
        JSContext.current()?.exception = JSValue(newErrorFromMessage: message, in: JSContext.current())
    }
}

/// Measures behind `$system.cpuUsage()` and `$system.networkThroughput()`: two
/// samples of the machine's cumulative counters a short window apart. Only
/// machine-wide counters that need no entitlement are read, so this works in
/// the sandboxed widget extension. iPhone and iPad report the API unsupported.
/// Interface names stay inside this type; nothing here is logged.
final class ScriptWidgetSystemMetrics {
    typealias InterfaceBytes = (received: UInt32, sent: UInt32)

    static let shared = ScriptWidgetSystemMetrics()
#if os(macOS)
    static let isSupported = true
#else
    static let isSupported = false
#endif
    /// The time between the two samples.
    static let window: TimeInterval = 0.2
    /// A measurement is reused for this long, so a script that asks again is not slowed down again.
    static let reuse: TimeInterval = 1

    private let lock = NSLock()
    private var lastCPU: (time: TimeInterval, value: Double)?
    private var lastNetwork: (time: TimeInterval, received: Double, sent: Double)?

    func cpuUsage() -> Double? {
        guard Self.isSupported else { return nil }
        lock.lock()
        defer { lock.unlock() }
        let now = ProcessInfo.processInfo.systemUptime
        if let last = lastCPU, now >= last.time, now - last.time < Self.reuse { return last.value }
        guard let before = Self.cpuTicks() else { return nil }
        Thread.sleep(forTimeInterval: Self.window)
        guard let after = Self.cpuTicks(), let value = Self.busyShare(before: before, after: after) else { return nil }
        lastCPU = (ProcessInfo.processInfo.systemUptime, value)
        return value
    }

    func networkThroughput() -> (received: Double, sent: Double)? {
        guard Self.isSupported else { return nil }
        lock.lock()
        defer { lock.unlock() }
        let now = ProcessInfo.processInfo.systemUptime
        if let last = lastNetwork, now >= last.time, now - last.time < Self.reuse { return (last.received, last.sent) }
        guard let before = Self.interfaceBytes() else { return nil }
        let start = ProcessInfo.processInfo.systemUptime
        Thread.sleep(forTimeInterval: Self.window)
        guard let after = Self.interfaceBytes() else { return nil }
        let end = ProcessInfo.processInfo.systemUptime
        guard let value = Self.throughput(before: before, after: after, seconds: end - start) else { return nil }
        lastNetwork = (end, value.received, value.sent)
        return value
    }

    /// Busy share between two samples of the user, system, idle and nice tick
    /// counters, clamped to 0…1. The counters are 32-bit and wrap, so the
    /// difference is taken modulo 2^32.
    static func busyShare(before: [UInt32], after: [UInt32]) -> Double? {
        guard before.count == 4, after.count == 4 else { return nil }
        let delta = zip(before, after).map { UInt64($1 &- $0) }
        let busy = delta[0] + delta[1] + delta[3]
        let total = busy + delta[2]
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(busy) / Double(total)))
    }

    /// Bytes per second over `seconds`, summed over the interfaces present in
    /// both samples. The counters are 32-bit: one wrap is undone modulo 2^32,
    /// and a step back (a counter that was reset) counts as no traffic.
    static func throughput(before: [String: InterfaceBytes], after: [String: InterfaceBytes], seconds: Double) -> (received: Double, sent: Double)? {
        guard seconds.isFinite, seconds > 0 else { return nil }
        func delta(_ old: UInt32, _ new: UInt32) -> UInt64 {
            let difference = new &- old
            return difference > UInt32.max / 2 ? 0 : UInt64(difference)
        }
        var received: UInt64 = 0, sent: UInt64 = 0
        for (name, new) in after {
            guard let old = before[name] else { continue }
            received += delta(old.received, new.received)
            sent += delta(old.sent, new.sent)
        }
        return (Double(received) / seconds, Double(sent) / seconds)
    }

#if os(macOS)
    /// User, system, idle and nice ticks of all processors together.
    private static func cpuTicks() -> [UInt32]? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        let ticks = info.cpu_ticks
        return [ticks.0, ticks.1, ticks.2, ticks.3]
    }

    /// Received and sent bytes of each link-layer interface that is not a loopback.
    private static func interfaceBytes() -> [String: InterfaceBytes]? {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0, let start = first else { return nil }
        defer { freeifaddrs(first) }
        var counters: [String: InterfaceBytes] = [:]
        for pointer in sequence(first: start, next: { $0.pointee.ifa_next }) {
            let entry = pointer.pointee
            guard let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK),
                  entry.ifa_flags & UInt32(IFF_LOOPBACK) == 0, let data = entry.ifa_data else { continue }
            let statistics = data.assumingMemoryBound(to: if_data.self).pointee
            counters[String(cString: entry.ifa_name)] = (statistics.ifi_ibytes, statistics.ifi_obytes)
        }
        return counters
    }
#else
    private static func cpuTicks() -> [UInt32]? { nil }
    private static func interfaceBytes() -> [String: InterfaceBytes]? { nil }
#endif
}
