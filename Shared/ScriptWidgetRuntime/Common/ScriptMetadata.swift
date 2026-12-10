//
//  ScriptMetadata.swift
//  ScriptWidget
//
//  Template metadata loaded from meta.json inside a script package.
//

import Foundation
import SwiftUI

struct ScriptMetadata: Codable, Equatable {
    var description: String?
    var category: String?
    var tags: [String]?
    var difficulty: String?
    var icon: String?
    var preview: String?
    var featured: Bool?

    static let empty = ScriptMetadata()
}

// MARK: - Package 2.0 manifest

enum WidgetPackageFamily: String, Codable, CaseIterable, Identifiable {
    case systemSmall
    case systemMedium
    case systemLarge
    case systemExtraLarge
    case systemExtraLargePortrait
    case accessoryCircular
    case accessoryRectangular
    case accessoryInline

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .systemSmall: "System Small"
        case .systemMedium: "System Medium"
        case .systemLarge: "System Large"
        case .systemExtraLarge: "System Extra Large"
        case .systemExtraLargePortrait: "System Extra Large Portrait"
        case .accessoryCircular: "Accessory Circular"
        case .accessoryRectangular: "Accessory Rectangular"
        case .accessoryInline: "Accessory Inline"
        }
    }
}

enum WidgetPackagePermission: String, Codable, CaseIterable, Identifiable {
    case network
    case location
    case health
    case calendar
    case reminders
    case remindersWrite
    case photos
    case services
    case music
    case storage
    case icloud
    case notifications, calendarWrite, maps, weather, alarms, documents, contacts, home
    case files
    case bluetooth

    var id: String { rawValue }

    var displayName: String { self == .remindersWrite ? "Modify Reminders" : rawValue.capitalized }
}

struct WidgetPackageAuthor: Codable, Equatable {
    var name: String
    var url: String?
}

struct WidgetPackageAction: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var description: String?
    var systemImage: String
    var function: String
}

enum WidgetPackageControlType: String, Codable, CaseIterable {
    case button
    case toggle
}

struct WidgetPackageControl: Codable, Equatable, Identifiable {
    var id: String
    var type: WidgetPackageControlType
    var title: String
    var subtitle: String?
    var systemImage: String
    /// Legacy direct JavaScript function reference. New manifests should use
    /// `actionID` so every system surface resolves the same declared action.
    var action: String?
    var actionID: String? = nil
    var stateKey: String?
}

struct WidgetPackagePushUpdates: Codable, Equatable {
    var registrationURL: String
    var channel: String
}

/// Opt-in local time transitions. Unknown fields are rejected by manifest decoding.
struct WidgetPackageTimeline: Codable, Equatable {
    var dailyTimes: [String]
    var timeZone: String?

    var isValid: Bool {
        guard (1...4).contains(dailyTimes.count), dailyTimes == dailyTimes.sorted(),
              Set(dailyTimes).count == dailyTimes.count,
              dailyTimes.allSatisfy({ $0.range(of: #"^(?:[01][0-9]|2[0-3]):[0-5][0-9]$"#, options: .regularExpression) != nil }) else { return false }
        return timeZone.map {
            $0.utf8.count <= 128 && ($0 == "UTC" || TimeZone.knownTimeZoneIdentifiers.contains($0)) && TimeZone(identifier: $0) != nil
        } ?? true
    }
}

/// Bounded planning without executing scripts, fetching data or granting access.
struct ScriptWidgetTimelinePlan {
    struct Entry {
        let date: Date
        let slot: Int
        let isProjection: Bool

        func environments(timeZone: TimeZone) -> [String: String] {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return ["timeline-date": formatter.string(from: date), "timeline-time-zone": timeZone.identifier,
                    "timeline-slot": String(slot), "timeline-is-projection": isProjection ? "true" : "false"]
        }
    }

    static let maximumEntries = 5
    let entries: [Entry]
    let reloadAfter: Date
    let timeZone: TimeZone

    init(schedule: WidgetPackageTimeline?, now: Date, fallbackReload: Date, timeZone systemZone: TimeZone = .current) {
        guard let schedule, schedule.isValid else {
            entries = [.init(date: now, slot: -1, isProjection: false)]
            reloadAfter = max(now.addingTimeInterval(60), fallbackReload)
            timeZone = systemZone
            return
        }
        timeZone = schedule.timeZone.flatMap(TimeZone.init(identifier:)) ?? systemZone
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let horizon = now.addingTimeInterval(86_400)
        let today = calendar.startOfDay(for: now)
        var transitions: [Date: Int] = [:]
        for day in -1...2 {
            guard let date = calendar.date(byAdding: .day, value: day, to: today) else { continue }
            for (slot, text) in schedule.dailyTimes.enumerated() {
                let parts = text.split(separator: ":").compactMap { Int($0) }
                guard let boundary = calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: date,
                                                   matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward) else { continue }
                // A DST gap can collapse multiple times onto the same instant.
                transitions[boundary] = max(transitions[boundary] ?? -1, slot)
            }
        }
        let ordered = transitions.sorted { $0.key < $1.key }
        let currentSlot = ordered.last(where: { $0.key <= now })?.value ?? schedule.dailyTimes.count - 1
        let future = ordered.filter { $0.key > now && $0.key <= horizon }
        let projected = Array(future.prefix(Self.maximumEntries - 1))
        entries = [.init(date: now, slot: currentSlot, isProjection: false)] + projected
            .map { .init(date: $0.key, slot: $0.value, isProjection: true) }
        let capacityDeadline = future.count > projected.count ? projected.last!.key : horizon
        reloadAfter = max(now.addingTimeInterval(60), min(fallbackReload, horizon, capacityDeadline))
    }
}

/// Public, versioned contract for a shareable ScriptWidget project. `meta.json`
/// remains readable for legacy packages, while every newly created/exported
/// package receives this authoritative `widget.json` manifest.
struct WidgetPackageManifest: Codable, Equatable {
    static let currentFormatVersion = 2
    static let defaultRuntimeVersion = "1.0"

    var formatVersion: Int
    var id: String
    var name: String
    var version: String
    var runtimeVersion: String
    var minimumRuntimeVersion: String? = nil
    var timeline: WidgetPackageTimeline? = nil
    var entry: String
    var supportedFamilies: [WidgetPackageFamily]
    var permissions: [WidgetPackagePermission]
    var networkDomains: [String]
    var plugins: [String]?
    var actions: [WidgetPackageAction]?
    var controls: [WidgetPackageControl]?
    var pushUpdates: WidgetPackagePushUpdates?
    var settings: [WidgetPackageSetting]? = nil
    var description: String?
    var category: String?
    var tags: [String]?
    var icon: String?
    var preview: String?
    var author: WidgetPackageAuthor?
    var license: String?

    static func newProject(name: String, metadata: ScriptMetadata? = nil) -> WidgetPackageManifest {
        WidgetPackageManifest(
            formatVersion: currentFormatVersion,
            id: "local.\(UUID().uuidString.lowercased())",
            name: name,
            version: "1.0.0",
            runtimeVersion: defaultRuntimeVersion,
            entry: "main.jsx",
            supportedFamilies: [.systemSmall, .systemMedium, .systemLarge],
            permissions: [],
            networkDomains: [],
            plugins: [],
            actions: [],
            controls: [],
            pushUpdates: nil,
            description: metadata?.description,
            category: metadata?.category,
            tags: metadata?.tags,
            icon: metadata?.icon,
            preview: metadata?.preview,
            author: nil,
            license: nil
        )
    }

    static func legacy(name: String, metadata: ScriptMetadata?) -> WidgetPackageManifest {
        var manifest = newProject(name: name, metadata: metadata)
        let slug = name.lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        manifest.id = "legacy.\(slug.isEmpty ? "widget" : slug)"
        return manifest
    }
}

enum WidgetPackageValidationSeverity: String, Codable {
    case warning
    case error
}

struct WidgetPackageValidationIssue: Codable, Equatable, Identifiable {
    let severity: WidgetPackageValidationSeverity
    let code: String
    let message: String

    var id: String { "\(severity.rawValue):\(code):\(message)" }
}

struct WidgetPackageValidationReport: Codable, Equatable {
    var issues: [WidgetPackageValidationIssue]

    var isValid: Bool { !issues.contains { $0.severity == .error } }
    var errors: [WidgetPackageValidationIssue] { issues.filter { $0.severity == .error } }
    var warnings: [WidgetPackageValidationIssue] { issues.filter { $0.severity == .warning } }
}

/// Public API minimum, distinct from Package 2.0's compiler ABI (runtimeVersion).
enum WidgetRuntimeRequirement {
    static func parse(_ text: String) -> (major: Int, minor: Int)? {
        guard text.utf8.count <= 7,
              text.range(of: #"^(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})$"#, options: .regularExpression) != nil else { return nil }
        let parts = text.split(separator: ".")
        guard parts.count == 2, let major = Int(parts[0]), let minor = Int(parts[1]) else { return nil }
        return (major, minor)
    }

    static func supports(_ minimum: String, current: String = ScriptWidgetBuildContract.nativeRuntimeAPIVersion) -> Bool {
        guard let requested = parse(minimum), let supported = parse(current) else { return false }
        return requested.major == supported.major && requested.minor <= supported.minor
    }
}

enum WidgetPackageManifestValidator {
    static func validate(_ manifest: WidgetPackageManifest, package: ScriptWidgetPackage, checkEntryExists: Bool = true) -> WidgetPackageValidationReport {
        var issues: [WidgetPackageValidationIssue] = []
        func error(_ code: String, _ message: String) {
            issues.append(.init(severity: .error, code: code, message: message))
        }
        func warning(_ code: String, _ message: String) {
            issues.append(.init(severity: .warning, code: code, message: message))
        }

        if manifest.formatVersion != WidgetPackageManifest.currentFormatVersion {
            error("unsupported_format", "Package format \(manifest.formatVersion) is not supported.")
        }
        if manifest.id.range(of: "^[A-Za-z0-9][A-Za-z0-9.-]{2,127}$", options: .regularExpression) == nil {
            error("invalid_id", "id must contain 3–128 letters, numbers, dots, or hyphens.")
        }
        if !ScriptWidgetPackageName.isValid(manifest.name) {
            error("invalid_name", "name must be a nonreserved package name, at most 80 characters/240 UTF-8 bytes, without path separators or control characters.")
        }
        if manifest.version.range(of: "^[0-9]+\\.[0-9]+\\.[0-9]+(?:-[0-9A-Za-z.-]+)?$", options: .regularExpression) == nil {
            error("invalid_version", "version must use semantic versioning, for example 1.0.0.")
        }
        if manifest.runtimeVersion != ScriptWidgetBuildContract.runtimeAPIVersion {
            error("unsupported_runtime", "Runtime \(manifest.runtimeVersion) is incompatible with \(ScriptWidgetBuildContract.runtimeAPIVersion).")
        }
        if let minimum = manifest.minimumRuntimeVersion {
            if WidgetRuntimeRequirement.parse(minimum) == nil {
                error("invalid_minimum_runtime", "minimumRuntimeVersion must be a canonical major.minor API version.")
            } else if !WidgetRuntimeRequirement.supports(minimum) {
                error("unsupported_minimum_runtime", "This package requires a newer or incompatible ScriptWidget Runtime. Update the app before running it.")
            }
        }
        let systemPermissions: Set<WidgetPackagePermission> = [.notifications, .calendarWrite, .maps, .weather, .alarms, .documents, .contacts, .home]
        if manifest.permissions.contains(where: { systemPermissions.contains($0) }), !WidgetRuntimeRequirement.supports("1.6", current: manifest.minimumRuntimeVersion ?? "0.0") {
            error("system_runtime", "System service capabilities require minimumRuntimeVersion 1.6 or later.")
        }
        if manifest.permissions.contains(.calendarWrite), !manifest.permissions.contains(.calendar) {
            error("calendar_write_permission", "calendarWrite also requires calendar.")
        }
        if manifest.permissions.contains(.bluetooth), !WidgetRuntimeRequirement.supports("1.9", current: manifest.minimumRuntimeVersion ?? "0.0") {
            error("bluetooth_runtime", "Bluetooth battery levels require minimumRuntimeVersion 1.9 or later.")
        }
        if manifest.permissions.contains(.icloud), !WidgetRuntimeRequirement.supports("1.5", current: manifest.minimumRuntimeVersion ?? "0.0") {
            error("icloud_runtime", "iCloud JSON requires minimumRuntimeVersion 1.5 or later.")
        }
        if let timeline = manifest.timeline, !timeline.isValid {
            error("invalid_timeline", "timeline requires 1–4 sorted unique dailyTimes in HH:mm and a valid timeZone.")
        }
        if manifest.entry.hasPrefix("/") || manifest.entry.contains("\\") {
            error("invalid_entry", "entry must be a package-relative POSIX path.")
        } else if let entryURL = package.resolvedPackageURL(relativePath: manifest.entry) {
            if !["js", "jsx"].contains(entryURL.pathExtension.lowercased()) {
                error("invalid_entry_type", "entry must be a .js or .jsx file.")
            } else if checkEntryExists && !FileManager.default.fileExists(atPath: entryURL.path) {
                error("missing_entry", "Entry file \(manifest.entry) does not exist.")
            }
        } else {
            error("invalid_entry", "entry escapes the package directory.")
        }
        if manifest.supportedFamilies.isEmpty {
            error("missing_families", "At least one supported widget family is required.")
        }
        if Set(manifest.supportedFamilies.map(\.rawValue)).count != manifest.supportedFamilies.count {
            error("duplicate_families", "supportedFamilies must not contain duplicates.")
        }
        if Set(manifest.permissions.map(\.rawValue)).count != manifest.permissions.count {
            error("duplicate_permissions", "permissions must not contain duplicates.")
        }
        if !manifest.networkDomains.isEmpty && !manifest.permissions.contains(.network) {
            error("undeclared_network", "networkDomains requires the network permission.")
        }
        if manifest.permissions.contains(.network) && manifest.networkDomains.isEmpty {
            error("missing_network_domains", "Network access must declare at least one host.")
        }
        if let plugins = manifest.plugins {
            if Set(plugins.map { $0.lowercased() }).count != plugins.count { error("duplicate_plugins", "plugins must contain unique identifiers.") }
            for plugin in plugins where plugin.range(of: "^[A-Za-z0-9][A-Za-z0-9.-]{2,127}$", options: .regularExpression) == nil {
                error("invalid_plugin", "Invalid plugin identifier: \(plugin).")
            }
            if !plugins.isEmpty && !manifest.permissions.contains(.network) { error("plugin_network", "Data source plugins require the network permission.") }
        }
        let actions = manifest.actions ?? []
        if actions.count > 16 { error("too_many_actions", "A package may declare at most 16 actions.") }
        if Set(actions.map { $0.id.lowercased() }).count != actions.count {
            error("duplicate_actions", "Action identifiers must be unique.")
        }
        for action in actions {
            if action.id.range(of: "^[A-Za-z0-9][A-Za-z0-9.-]{0,63}$", options: .regularExpression) == nil {
                error("invalid_action_id", "Invalid action identifier: \(action.id).")
            }
            let title = action.title.trimmingCharacters(in: .whitespacesAndNewlines)
            if title.isEmpty || action.title.count > 40 {
                error("invalid_action_title", "Action titles must contain 1–40 characters.")
            }
            if let description = action.description, description.count > 160 {
                error("invalid_action_description", "Action descriptions may contain at most 160 characters.")
            }
            if action.systemImage.range(of: "^[A-Za-z0-9][A-Za-z0-9.-]{0,79}$", options: .regularExpression) == nil {
                error("invalid_action_image", "Action systemImage must be an SF Symbols name.")
            }
            if action.function.range(of: "^[A-Za-z_$][A-Za-z0-9_$]{0,63}$", options: .regularExpression) == nil {
                error("invalid_action_function", "Action function must be a JavaScript function identifier.")
            }
        }
        if let controls = manifest.controls {
            if controls.count > 8 { error("too_many_controls", "A package may declare at most 8 controls.") }
            if Set(controls.map { $0.id.lowercased() }).count != controls.count {
                error("duplicate_controls", "Control identifiers must be unique.")
            }
            for control in controls {
                if control.id.range(of: "^[A-Za-z0-9][A-Za-z0-9.-]{0,63}$", options: .regularExpression) == nil {
                    error("invalid_control_id", "Invalid control identifier: \(control.id).")
                }
                if control.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || control.title.count > 40 {
                    error("invalid_control_title", "Control titles must contain 1–40 characters.")
                }
                if control.systemImage.range(of: "^[A-Za-z0-9][A-Za-z0-9.-]{0,79}$", options: .regularExpression) == nil {
                    error("invalid_control_image", "Control systemImage must be an SF Symbols name.")
                }
                if control.action != nil && control.actionID != nil {
                    error("ambiguous_control_action", "Controls must declare either action or actionID, not both.")
                } else if let action = control.action {
                    if action.range(of: "^[A-Za-z_$][A-Za-z0-9_$]{0,63}$", options: .regularExpression) == nil {
                        error("invalid_control_action", "Control action must be a JavaScript function identifier.")
                    }
                } else if let actionID = control.actionID {
                    if !actions.contains(where: { $0.id.caseInsensitiveCompare(actionID) == .orderedSame }) {
                        error("missing_control_action", "Control \(control.id) references unknown action \(actionID).")
                    }
                } else {
                    error("missing_control_action", "Controls must declare actionID or the legacy action field.")
                }
                if control.type == .toggle {
                    guard let stateKey = control.stateKey,
                          stateKey.range(of: "^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$", options: .regularExpression) != nil else {
                        error("invalid_control_state", "Toggle controls require a valid stateKey.")
                        continue
                    }
                    if !manifest.permissions.contains(.storage) {
                        error("control_storage", "Toggle controls require the storage permission.")
                    }
                } else if control.stateKey != nil {
                    error("button_control_state", "Button controls must not declare stateKey.")
                }
            }
        }
        WidgetPackageSettings.validate(manifest, error: error)
        if let push = manifest.pushUpdates {
            if !manifest.permissions.contains(.network) {
                error("push_network", "pushUpdates requires the network permission.")
            }
            if let url = URL(string: push.registrationURL),
               url.scheme?.lowercased() == "https",
               let host = url.host,
               isPublicHost(host),
               matchesDeclaredHost(host, declarations: manifest.networkDomains) {
                // Validated above.
            } else {
                error("invalid_push_url", "pushUpdates.registrationURL must be a public HTTPS URL on a declared network domain.")
            }
            if push.channel.range(of: "^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$", options: .regularExpression) == nil {
                error("invalid_push_channel", "pushUpdates.channel must be a stable 1–128 character identifier.")
            }
        }
        for domain in manifest.networkDomains {
            let normalized = domain.lowercased()
            if domain != normalized
                || normalized.contains("://")
                || normalized.contains("/")
                || normalized.contains(":")
                || normalized.hasPrefix(".")
                || normalized.hasSuffix(".")
                || normalized.range(of: "^[a-z0-9*.-]+$", options: .regularExpression) == nil
                || (normalized.contains("*") && !normalized.hasPrefix("*.")) {
                error("invalid_network_domain", "Invalid network host declaration: \(domain).")
            }
        }
        if let tags = manifest.tags {
            if tags.count > 20 { error("too_many_tags", "A package may declare at most 20 tags.") }
            if Set(tags.map { $0.lowercased() }).count != tags.count {
                warning("duplicate_tags", "Duplicate tags should be removed.")
            }
        }
        if let authorURL = manifest.author?.url,
           URL(string: authorURL)?.scheme?.lowercased() != "https" {
            error("invalid_author_url", "author.url must use HTTPS.")
        }
        if let preview = manifest.preview,
           package.resolvedPackageURL(relativePath: preview) == nil {
            error("invalid_preview", "preview escapes the package directory.")
        }
        return WidgetPackageValidationReport(issues: issues)
    }

    private static func matchesDeclaredHost(_ host: String, declarations: [String]) -> Bool {
        let value = host.lowercased()
        return declarations.contains { declaration in
            if declaration.hasPrefix("*.") {
                let suffix = String(declaration.dropFirst(2))
                return value != suffix && value.hasSuffix("." + suffix)
            }
            return value == declaration
        }
    }

    private static func isPublicHost(_ host: String) -> Bool {
        let value = host.lowercased()
        if value == "localhost" || value == "::1" || value.hasSuffix(".local") ||
            value.hasPrefix("127.") || value.hasPrefix("10.") || value.hasPrefix("192.168.") {
            return false
        }
        let parts = value.split(separator: ".")
        if parts.count == 4, parts.first == "172", let second = Int(parts[1]), (16...31).contains(second) {
            return false
        }
        return true
    }
}

enum ScriptCategory: String, CaseIterable, Identifiable {
    case starter
    case time
    case weather
    case system
    case health
    case finance
    case productivity
    case fun

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .starter:      return "Starter"
        case .time:         return "Time & Date"
        case .weather:      return "Weather"
        case .system:       return "System"
        case .health:       return "Health"
        case .finance:      return "Finance"
        case .productivity: return "Productivity"
        case .fun:          return "Fun"
        }
    }

    var systemImage: String {
        switch self {
        case .starter:      return "square.dashed"
        case .time:         return "clock.fill"
        case .weather:      return "cloud.sun.fill"
        case .system:       return "cpu.fill"
        case .health:       return "heart.fill"
        case .finance:      return "chart.line.uptrend.xyaxis"
        case .productivity: return "checkmark.circle.fill"
        case .fun:          return "gamecontroller.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .starter:      return .gray
        case .time:         return .blue
        case .weather:      return .cyan
        case .system:       return .indigo
        case .health:       return .pink
        case .finance:      return .green
        case .productivity: return .orange
        case .fun:          return .purple
        }
    }
}

enum ScriptDifficulty: String, CaseIterable {
    case beginner
    case medium
    case advanced

    var displayName: String {
        switch self {
        case .beginner: return "Beginner"
        case .medium:   return "Intermediate"
        case .advanced: return "Advanced"
        }
    }
}

// MARK: - Settings 1.0

/// A value in widget.json `settings[].default`: true/false, a number or text.
enum WidgetSettingValue: Codable, Equatable {
    case bool(Bool)
    case number(Double)
    case string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else { self = .string(try container.decode(String.self)) }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        }
    }

    var jsonValue: Any {
        switch self {
        case .bool(let value): return value
        case .number(let value): return value
        case .string(let value): return value
        }
    }
}

struct WidgetPackageSettingOption: Codable, Equatable {
    var value: String
    var title: String
}

/// One declared setting. Mirrors Web/preview-engine/src/package/settings.js.
struct WidgetPackageSetting: Codable, Equatable {
    var key: String
    var type: String
    var title: String
    var `default`: WidgetSettingValue?
    var options: [WidgetPackageSettingOption]?
    var min: Double?
    var max: Double?
    var step: Double?
    var maxLength: Double?
    var placeholder: String?

    static let allowedKeys: Set<String> = ["key", "type", "title", "default", "options", "min", "max", "step", "maxLength", "placeholder"]
}

/// Settings 1.0: the app draws a form from the declarations and saves the values in
/// the package's own storage under `settings.v1`; scripts read them from `$settings`.
enum WidgetPackageSettings {
    static let storageKey = "settings.v1"
    static let runtimeVersion = "1.7"
    static let types = ["toggle", "choice", "text", "number", "date", "color", "place", "calendar"]
    static let maximumSettings = 24
    static let maximumOptions = 16
    static let maximumTitle = 40
    static let maximumOptionValue = 64
    static let maximumText = 500
    static let defaultTextLength = 100
    static let maximumPlaceholder = 80
    static let maximumPlaceName = 80
    static let maximumCalendarID = 256
    static let maximumStoredBytes = 8_192

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static func validDate(_ text: String) -> Bool {
        guard matches(text, "^[0-9]{4}-[0-9]{2}-[0-9]{2}$") else { return false }
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1900...2200).contains(parts[0]) else { return false }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        guard let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return false }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        return check.year == parts[0] && check.month == parts[1] && check.day == parts[2]
    }

    static func validColor(_ text: String) -> Bool { matches(text, "^#[0-9A-F]{6}$") }

    static func validate(_ manifest: WidgetPackageManifest, error: (String, String) -> Void) {
        guard let settings = manifest.settings else { return }
        if !WidgetRuntimeRequirement.supports(runtimeVersion, current: manifest.minimumRuntimeVersion ?? "0.0") {
            error("settings_runtime", "settings require minimumRuntimeVersion 1.7 or later.")
        }
        if settings.isEmpty { error("empty_settings", "settings must declare at least one setting, or be left out.") }
        if settings.count > maximumSettings { error("too_many_settings", "A package may declare at most \(maximumSettings) settings.") }
        var seen = Set<String>()
        for setting in settings {
            let name = setting.key
            guard matches(name, "^[a-z][A-Za-z0-9]{0,31}$") else {
                error("invalid_setting_key", "Setting key \(name) must start with a lowercase letter and contain 1–32 letters or digits.")
                continue
            }
            if seen.contains(name.lowercased()) { error("duplicate_settings", "Setting key \(name) is declared twice.") }
            seen.insert(name.lowercased())
            guard types.contains(setting.type) else {
                error("invalid_setting_type", "Setting \(name) has an unknown type \(setting.type).")
                continue
            }
            if setting.title.trimmingCharacters(in: .whitespaces).isEmpty || setting.title.count > maximumTitle {
                error("invalid_setting_title", "Setting \(name) needs a title of 1–\(maximumTitle) characters.")
            }
            let allowed: [String: Set<String>] = [
                "toggle": ["default"], "choice": ["default", "options"], "text": ["default", "maxLength", "placeholder"],
                "number": ["default", "min", "max", "step"], "date": ["default"], "color": ["default"], "place": [], "calendar": [],
            ]
            let present: [(String, Bool)] = [
                ("default", setting.default != nil), ("options", setting.options != nil), ("min", setting.min != nil), ("max", setting.max != nil),
                ("step", setting.step != nil), ("maxLength", setting.maxLength != nil), ("placeholder", setting.placeholder != nil),
            ]
            for (field, isPresent) in present where isPresent && !(allowed[setting.type] ?? []).contains(field) {
                error("invalid_setting_field", "Setting \(name) of type \(setting.type) cannot declare \(field).")
            }
            switch setting.type {
            case "toggle":
                if let value = setting.default, case .bool = value {} else if setting.default != nil {
                    error("invalid_setting_default", "Setting \(name) needs a true or false default.")
                }
            case "choice":
                let options = setting.options ?? []
                if options.isEmpty || options.count > maximumOptions { error("invalid_setting_options", "Setting \(name) needs 1–\(maximumOptions) options.") }
                var values = Set<String>()
                for option in options {
                    if option.value.isEmpty || option.value.count > maximumOptionValue || option.value.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7F }) {
                        error("invalid_setting_options", "Setting \(name) has an option value that is empty, too long or contains control characters.")
                    }
                    if option.title.trimmingCharacters(in: .whitespaces).isEmpty || option.title.count > maximumTitle {
                        error("invalid_setting_options", "Setting \(name) has an option without a 1–\(maximumTitle) character title.")
                    }
                    if values.contains(option.value) { error("invalid_setting_options", "Setting \(name) has the option \(option.value) twice.") }
                    values.insert(option.value)
                }
                if let value = setting.default {
                    if case .string(let text) = value, values.contains(text) {} else {
                        error("invalid_setting_default", "Setting \(name) needs a default that is one of its options.")
                    }
                }
            case "text":
                let maximum = setting.maxLength ?? Double(defaultTextLength)
                if maximum.rounded() != maximum || maximum < 1 || maximum > Double(maximumText) {
                    error("invalid_setting_length", "Setting \(name) needs a maxLength from 1 to \(maximumText).")
                }
                if let value = setting.default {
                    if case .string(let text) = value, Double(text.count) <= maximum {} else {
                        error("invalid_setting_default", "Setting \(name) needs a text default of at most \(Int(maximum)) characters.")
                    }
                }
                if let placeholder = setting.placeholder, placeholder.count > maximumPlaceholder {
                    error("invalid_setting_placeholder", "Setting \(name) has a placeholder longer than \(maximumPlaceholder) characters.")
                }
            case "number":
                if let min = setting.min, let max = setting.max, min < max {} else {
                    error("invalid_setting_range", "Setting \(name) needs min and max, with min below max.")
                }
                if let step = setting.step, !(step > 0) { error("invalid_setting_range", "Setting \(name) needs a step above zero.") }
                if let value = setting.default {
                    if case .number(let number) = value, let min = setting.min, let max = setting.max, number >= min, number <= max {} else {
                        error("invalid_setting_default", "Setting \(name) needs a number default between min and max.")
                    }
                }
            case "date":
                if let value = setting.default {
                    if case .string(let text) = value, validDate(text) {} else {
                        error("invalid_setting_default", "Setting \(name) needs a date default written as YYYY-MM-DD.")
                    }
                }
            case "color":
                if let value = setting.default {
                    if case .string(let text) = value, validColor(text) {} else {
                        error("invalid_setting_default", "Setting \(name) needs a color default written as #RRGGBB in capitals.")
                    }
                }
            case "calendar":
                if !manifest.permissions.contains(.calendar) {
                    error("setting_calendar_permission", "Setting \(name) picks a calendar, which requires the calendar permission.")
                }
            default:
                break
            }
        }
    }

    /// The value a setting has when nothing valid is saved.
    static func defaultValue(_ setting: WidgetPackageSetting) -> Any {
        if let value = setting.default { return value.jsonValue }
        switch setting.type {
        case "toggle": return false
        case "choice": return setting.options?.first?.value ?? ""
        case "text": return ""
        case "number": return setting.min ?? 0
        default: return NSNull()
        }
    }

    private static func number(_ value: Any) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        return double.isFinite ? double : nil
    }

    private static func isBool(_ value: Any) -> Bool {
        guard let number = value as? NSNumber else { return false }
        return CFGetTypeID(number) == CFBooleanGetTypeID()
    }

    /// Whether a saved value fits its declaration.
    static func isValid(_ setting: WidgetPackageSetting, value: Any) -> Bool {
        switch setting.type {
        case "toggle": return isBool(value)
        case "choice":
            guard let text = value as? String else { return false }
            return (setting.options ?? []).contains { $0.value == text }
        case "text":
            guard let text = value as? String else { return false }
            let maximum = Int(setting.maxLength ?? Double(defaultTextLength))
            let forbidden = text.unicodeScalars.contains { scalar in
                (scalar.value < 0x20 && ![0x09, 0x0A, 0x0D].contains(scalar.value)) || scalar.value == 0x7F
            }
            return text.count <= maximum && !forbidden
        case "number":
            guard let number = number(value), let min = setting.min, let max = setting.max else { return false }
            return number >= min && number <= max
        case "date": return (value as? String).map(validDate) ?? false
        case "color": return (value as? String).map(validColor) ?? false
        case "place":
            guard let place = value as? [String: Any], Set(place.keys).isSubset(of: ["name", "latitude", "longitude"]),
                  let name = place["name"] as? String, !name.trimmingCharacters(in: .whitespaces).isEmpty, name.count <= maximumPlaceName,
                  let latitude = place["latitude"].flatMap(number), let longitude = place["longitude"].flatMap(number) else { return false }
            return (-90...90).contains(latitude) && (-180...180).contains(longitude)
        case "calendar":
            guard let text = value as? String else { return false }
            return !text.isEmpty && text.count <= maximumCalendarID
        default: return false
        }
    }

    /// Merges saved values over the defaults. `saved` is the stored record,
    /// `{ "formatVersion": 1, "values": {...} }`, as an object or JSON text.
    static func resolve(_ declarations: [WidgetPackageSetting]?, saved: Any?) -> [String: Any] {
        var record = saved
        if let text = saved as? String { record = text.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) } }
        var values: [String: Any] = [:]
        if let object = record as? [String: Any], let version = object["formatVersion"].flatMap(number), version == 1,
           !isBool(object["formatVersion"] as Any), let saved = object["values"] as? [String: Any] {
            values = saved
        }
        var result: [String: Any] = [:]
        for setting in declarations ?? [] {
            if let value = values[setting.key], isValid(setting, value: value) { result[setting.key] = value }
            else { result[setting.key] = defaultValue(setting) }
        }
        return result
    }

    /// The record the app saves. Values that do not fit are dropped.
    static func record(_ declarations: [WidgetPackageSetting]?, values: [String: Any]) throws -> [String: Any] {
        var kept: [String: Any] = [:]
        for setting in declarations ?? [] {
            if let value = values[setting.key], isValid(setting, value: value) { kept[setting.key] = value }
        }
        let record: [String: Any] = ["formatVersion": 1, "values": kept]
        let data = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
        guard data.count <= maximumStoredBytes else {
            throw NSError(domain: "ScriptWidget.Settings", code: 1, userInfo: [NSLocalizedDescriptionKey: "Saved settings are limited to \(maximumStoredBytes) bytes."])
        }
        return record
    }
}
