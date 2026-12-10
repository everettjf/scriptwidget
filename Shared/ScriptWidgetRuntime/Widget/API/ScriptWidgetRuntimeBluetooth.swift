//
//  ScriptWidgetRuntimeBluetooth.swift
//  ScriptWidget
//
//  Runtime 1.9 `$bluetooth`: read-only battery levels of connected accessories.
//

import Foundation
import JavaScriptCore
#if os(macOS)
import IOKit
#endif

@objc protocol ScriptWidgetRuntimeBluetoothExports: JSExport {
    static func isAvailable() -> Bool
    static func authorizationStatus() -> String
    static func devices() -> ScriptWidgetRuntimePromise
}

enum ScriptWidgetBluetoothError: String, LocalizedError {
    case permission, unsupported, readOnly, queryLimit
    var errorDescription: String? {
        switch self {
        case .permission: "[permission_denied] Declare bluetooth in widget.json"
        case .unsupported: "[unsupported_platform] $bluetooth.devices is not supported on iPhone and iPad in this release"
        case .readOnly: "[timeline_read_only] Read Bluetooth batteries in the current entry"
        case .queryLimit: "[query_limit] Too many system data queries"
        }
    }
}

/// One accessory as a script sees it: never an address, serial number or other identifier.
struct ScriptWidgetBluetoothAccessory: Equatable {
    let name: String
    let kind: String
    /// 0…1.
    let level: Double
    /// nil when the system does not say.
    let charging: Bool?
}

/// Pure rules of `$bluetooth`, shared with the Android, Linux and Web implementations.
enum ScriptWidgetBluetoothRules {
    static let kinds = ["headphones", "mouse", "keyboard", "trackpad", "other"]
    static let maximumItems = 16
    static let maximumNameCharacters = 64

    /// The kind from the accessory category the system reports, else from the name.
    static func kind(category: String?, name: String) -> String {
        let text = ((category ?? "") + " " + name).lowercased()
        if ["airpods", "headphone", "headset", "earbud", "buds", "beats"].contains(where: text.contains) { return "headphones" }
        if text.contains("trackpad") || text.contains("touchpad") { return "trackpad" }
        if text.contains("mouse") { return "mouse" }
        if text.contains("keyboard") { return "keyboard" }
        return "other"
    }

    /// The name without control or format characters, trimmed, at most 64 characters; nil when nothing is left.
    static func name(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let scalars = raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && $0.properties.generalCategory != .format }
        var value = String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
        if value.count > maximumNameCharacters { value = String(value.prefix(maximumNameCharacters)).trimmingCharacters(in: .whitespacesAndNewlines) }
        return value.isEmpty ? nil : value
    }

    static func fallbackName(kind: String) -> String {
        switch kind {
        case "headphones": "Headphones"
        case "mouse": "Mouse"
        case "keyboard": "Keyboard"
        case "trackpad": "Trackpad"
        default: "Accessory"
        }
    }

    /// A whole percentage as 0…1; nil when out of range.
    static func level(percent: Int) -> Double? {
        (0...100).contains(percent) ? Double(percent) / 100 : nil
    }

    /// Sorted by name, at most 16.
    static func bounded(_ accessories: [ScriptWidgetBluetoothAccessory]) -> [ScriptWidgetBluetoothAccessory] {
        Array(accessories.sorted { ($0.name, $0.kind, $0.level) < ($1.name, $1.kind, $1.level) }.prefix(maximumItems))
    }

    /// `{status, items}` with exactly the documented fields.
    static func reply(_ accessories: [ScriptWidgetBluetoothAccessory]) -> [String: Any] {
        ["status": "ok", "items": bounded(accessories).map { accessory -> [String: Any] in
            ["name": accessory.name, "kind": accessory.kind, "battery": ["level": accessory.level],
             "charging": accessory.charging.map { $0 as Any } ?? NSNull()]
        }]
    }
}

protocol ScriptWidgetBluetoothProviding {
    /// This system can read accessory batteries at all.
    func isSupported() -> Bool
    /// The connected accessories that report a battery. May block briefly; never called on the JavaScript thread's wait.
    func read() -> [ScriptWidgetBluetoothAccessory]
}

/// macOS: the battery that Apple's Bluetooth keyboards, mice and trackpads publish in the I/O
/// Registry (`AppleDeviceManagementHIDEventService`, `BatteryPercent`). Reading registry
/// properties needs no entitlement. AirPods and other headphones do not publish a battery there;
/// the only other sources are private frameworks, so they are not listed. iPhone and iPad have no
/// public API for accessory batteries.
struct ScriptWidgetBluetoothSystemProvider: ScriptWidgetBluetoothProviding {
    func isSupported() -> Bool {
        #if os(macOS)
        return true
        #else
        return false
        #endif
    }

    func read() -> [ScriptWidgetBluetoothAccessory] {
        #if os(macOS)
        var iterator: io_iterator_t = 0
        // MACH_PORT_NULL selects the default main port.
        guard IOServiceGetMatchingServices(0, IOServiceMatching("AppleDeviceManagementHIDEventService"), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var accessories: [ScriptWidgetBluetoothAccessory] = []
        // Only these properties are read: never DeviceAddress, SerialNumber or BD_ADDR.
        func property(_ service: io_object_t, _ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        var visited = 0
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            visited += 1
            guard visited <= 64 else { continue }
            guard let percent = property(service, "BatteryPercent") as? Int, let level = ScriptWidgetBluetoothRules.level(percent: percent) else { continue }
            let category = property(service, "Accessory Category") as? String
            let named = ScriptWidgetBluetoothRules.name(property(service, "Product") as? String)
            let kind = ScriptWidgetBluetoothRules.kind(category: category, name: named ?? "")
            accessories.append(ScriptWidgetBluetoothAccessory(name: named ?? ScriptWidgetBluetoothRules.fallbackName(kind: kind), kind: kind, level: level, charging: nil))
        }
        return accessories
        #else
        return []
        #endif
    }
}

@objc final class ScriptWidgetRuntimeBluetooth: NSObject, ScriptWidgetRuntimeBluetoothExports {
    /// A valid Package 2.0 manifest that declares `bluetooth`. Legacy packages declare nothing.
    static func permitted(_ state: ScriptWidgetRunningState) -> Bool {
        guard state.isCurrentExecution, let manifest = state.package.readManifest(), manifest.permissions.contains(.bluetooth) else { return false }
        return WidgetPackageManifestValidator.validate(manifest, package: state.package, checkEntryExists: false).isValid
    }

    private static func provider(_ state: ScriptWidgetRunningState) -> any ScriptWidgetBluetoothProviding {
        #if DEBUG
        if let value = state.bluetoothProviderForTesting { return value }
        #endif
        return ScriptWidgetBluetoothSystemProvider()
    }

    static func isAvailable() -> Bool {
        guard let state = JSContext.current()?.scriptWidgetRunningState, permitted(state) else { return false }
        return provider(state).isSupported()
    }

    /// `undeclared` without the permission; `unavailable` where accessories cannot be read; otherwise `authorized`.
    static func authorizationStatus() -> String {
        guard let state = JSContext.current()?.scriptWidgetRunningState, permitted(state) else { return "undeclared" }
        return provider(state).isSupported() ? "authorized" : "unavailable"
    }

    static func devices() -> ScriptWidgetRuntimePromise {
        let state = JSContext.current()?.scriptWidgetRunningState
        return ScriptWidgetRuntimePromise { resolve, reject in
            guard let state, permitted(state) else { reject.call(withArguments: [ScriptWidgetBluetoothError.permission.localizedDescription]); return }
            guard !state.isTimelineProjection && !state.isLiveActivityPresentation else { reject.call(withArguments: [ScriptWidgetBluetoothError.readOnly.localizedDescription]); return }
            guard state.executionSession.registerDataQuery() else { reject.call(withArguments: [ScriptWidgetBluetoothError.queryLimit.localizedDescription]); return }
            let source = provider(state)
            guard source.isSupported() else { reject.call(withArguments: [ScriptWidgetBluetoothError.unsupported.localizedDescription]); return }
            let cancellation = ScriptWidgetQueryCancellation(session: state.executionSession)
            let work = DispatchWorkItem {
                cancellation.complete()
                guard state.isCurrentExecution else { return }
                let reply = ScriptWidgetBluetoothRules.reply(source.read())
                state.executionSession.callbackQueue.async {
                    guard state.isCurrentExecution else { return }
                    guard permitted(state) else { reject.call(withArguments: [ScriptWidgetBluetoothError.permission.localizedDescription]); return }
                    resolve.call(withArguments: [reply])
                }
            }
            guard cancellation.install({ work.cancel() }) else { return }
            DispatchQueue.global(qos: .userInitiated).async(execute: work)
        }
    }
}
