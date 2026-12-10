//
//  ScriptWidgetSettingsView.swift
//  ScriptWidget
//
//  Settings 1.0: the form drawn from a package's declared settings. Values are
//  saved in the package's own storage under `settings.v1`, where `$settings`
//  reads them. The form never runs package JavaScript.
//

import Foundation
import SwiftUI
import MapKit
import EventKit
import WidgetKit

enum ScriptWidgetSettingsError: LocalizedError {
    case unavailable, invalid, tooLarge

    var errorDescription: String? {
        switch self {
        case .unavailable: return "Settings storage is not available."
        case .invalid: return "This widget's settings declaration is not valid."
        case .tooLarge: return "These settings are too large to save."
        }
    }
}

/// Reads and writes `settings.v1` in the package's storage namespace, under the
/// same cross-process lock as `$storage`.
struct ScriptWidgetSettingsStore {
    let package: ScriptWidgetPackage
    let declarations: [WidgetPackageSetting]
    private let container: URL?
    private let defaults: any ScriptWidgetStorageBackend
    private let namespace: String

    init(package: ScriptWidgetPackage, container: URL?, defaults: any ScriptWidgetStorageBackend, namespace: String) throws {
        guard let manifest = package.readManifest(), let settings = manifest.settings,
              WidgetPackageManifestValidator.validate(manifest, package: package, checkEntryExists: false).isValid else {
            throw ScriptWidgetSettingsError.invalid
        }
        self.package = package
        self.declarations = settings
        self.container = container
        self.defaults = defaults
        self.namespace = namespace
    }

    static func live(package: ScriptWidgetPackage) throws -> Self {
        if let context = sharedScriptManager.storageContext {
            let snapshot = try ScriptWidgetExecutionSnapshot(name: package.name, role: .source, context: context)
            return try Self(package: package, container: snapshot.context.container, defaults: snapshot.context.defaults, namespace: snapshot.storageNamespace)
        }
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.everettjf.scriptwidget"),
              let defaults = UserDefaults(suiteName: "group.everettjf.scriptwidget") else { throw ScriptWidgetSettingsError.unavailable }
        return try Self(package: package, container: container, defaults: ScriptWidgetLegacyStorageBackend(defaults, container: container), namespace: "script.\(package.name).")
    }

    /// Moves a configuration saved by Records & Configuration into `settings.v1`
    /// once, for the record kinds that now declare settings. Safe to call every time.
    @discardableResult
    func migrateLegacyConfiguration() throws -> ScriptWidgetSettingsMigration.Outcome {
        guard ScriptWidgetSettingsMigration.appliesTo(package), let kind = try? ScriptWidgetRecordKind.load(package: package) else {
            return .notApplicable
        }
        return try ScriptWidgetSettingsMigration.migrate(kind: kind, declarations: declarations, container: container,
                                                         defaults: defaults, namespace: namespace)
    }

    /// The values `$settings` would show now.
    func read() throws -> [String: Any] {
        _ = defaults.synchronize()
        let saved = try defaults.readValue(forKey: namespace + WidgetPackageSettings.storageKey)
        let record = (saved as? Data).flatMap { try? JSONSerialization.jsonObject(with: $0) } ?? saved
        return WidgetPackageSettings.resolve(declarations, saved: record)
    }

    func save(_ values: [String: Any]) throws {
        let record: [String: Any]
        do { record = try WidgetPackageSettings.record(declarations, values: values) } catch { throw ScriptWidgetSettingsError.tooLarge }
        let data = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys, .withoutEscapingSlashes])
        let key = WidgetPackageSettings.storageKey
        let saved = ScriptWidgetAtomicPreferences.mutate(container: container, defaults: defaults, namespace: namespace) { store in
            try store.writeValue(data, forKey: namespace + key)
            return true
        }
        guard saved else { throw ScriptWidgetSettingsError.unavailable }
    }

    func reset() throws {
        let key = WidgetPackageSettings.storageKey
        let removed = ScriptWidgetAtomicPreferences.mutate(container: container, defaults: defaults, namespace: namespace) { store in
            try store.removeValue(forKey: namespace + key)
            return true
        }
        guard removed else { throw ScriptWidgetSettingsError.unavailable }
    }
}

struct ScriptWidgetForkError: LocalizedError {
    let errorDescription: String?
}

/// Duplicate on iPhone, iPad and Mac: a new package named "<name> Copy" with a
/// fresh identity, so it no longer follows Gallery updates, and empty storage
/// of its own. Only the Settings 1.0 values are carried over.
enum ScriptWidgetFork {
    @MainActor
    static func duplicate(_ package: ScriptWidgetPackage, values: [String: Any]? = nil) -> Result<ScriptModel, ScriptWidgetForkError> {
        let result = sharedScriptManager.duplicateScript(sourcePackageName: package.name)
        guard result.0 else { return .failure(ScriptWidgetForkError(errorDescription: result.1)) }
        let copy = sharedScriptManager.getScriptPackage(packageName: result.1)
        if ScriptWidgetSettingsView.isAvailable(for: package) {
            let source = try? ScriptWidgetSettingsStore.live(package: package)
            if values == nil { _ = try? source?.migrateLegacyConfiguration() }
            let carried = values ?? (try? source?.read())
            if let carried, let store = try? ScriptWidgetSettingsStore.live(package: copy) {
                try? store.save(carried)
            }
        }
        NotificationCenter.default.post(name: ScriptWidgetFork.createdNotification, object: copy.name)
        return .success(ScriptModel(package: copy))
    }

    static let createdNotification = Notification.Name("ScriptWidgetFork.created")
}

@MainActor
final class ScriptWidgetSettingsModel: ObservableObject {
    let package: ScriptWidgetPackage
    @Published var values: [String: Any] = [:]
    @Published private(set) var declarations: [WidgetPackageSetting] = []
    @Published var message: String?
    @Published private(set) var loaded = false
    private var store: ScriptWidgetSettingsStore?

    init(package: ScriptWidgetPackage) {
        self.package = package
    }

    func load() {
        do {
            let store = try ScriptWidgetSettingsStore.live(package: package)
            self.store = store
            declarations = store.declarations
            // A malformed old configuration is left as it is; the form shows the defaults.
            _ = try? store.migrateLegacyConfiguration()
            values = try store.read()
            message = nil
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "Settings could not be read."
        }
        loaded = true
    }

    func save() -> Bool {
        guard let store else { return false }
        do {
            try store.save(values)
            WidgetCenter.shared.reloadAllTimelines()
            return true
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "Settings could not be saved."
            return false
        }
    }

    func resetToDefaults() {
        guard let store else { return }
        do {
            try store.reset()
            values = try store.read()
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "Settings could not be reset."
        }
    }

    /// Makes the copy behind "Edit Code", carrying the values now in the form.
    func fork() -> ScriptModel? {
        switch ScriptWidgetFork.duplicate(package, values: values) {
        case .success(let model): return model
        case .failure(let error): message = error.localizedDescription; return nil
        }
    }

    func binding<T>(_ key: String, fallback: T) -> Binding<T> {
        Binding(get: { self.values[key] as? T ?? fallback }, set: { self.values[key] = $0 })
    }
}

/// The form for a package that declares Settings 1.0. "Edit Code" makes a copy
/// with the values in the form and hands it to `onEditCode` to open.
struct ScriptWidgetSettingsView: View {
    @StateObject private var model: ScriptWidgetSettingsModel
    @Environment(\.dismiss) private var dismiss
    private let onEditCode: ((ScriptModel) -> Void)?

    init(package: ScriptWidgetPackage, onEditCode: ((ScriptModel) -> Void)? = nil) {
        _model = StateObject(wrappedValue: ScriptWidgetSettingsModel(package: package))
        self.onEditCode = onEditCode
    }

    static func isAvailable(for package: ScriptWidgetPackage) -> Bool {
        package.readManifest()?.settings?.isEmpty == false
    }

    var body: some View {
        NavigationStack {
            Form {
                if let message = model.message {
                    Section { Text(message).foregroundStyle(.secondary) }
                }
                Section {
                    ForEach(model.declarations, id: \.key) { setting in
                        ScriptWidgetSettingRow(setting: setting, model: model)
                    }
                }
                Section {
                    Button("Reset to Defaults", role: .destructive) { model.resetToDefaults() }
                        .disabled(model.declarations.isEmpty)
                    if let onEditCode {
                        Button("Edit Code") {
                            if let copy = model.fork() { dismiss(); onEditCode(copy) }
                        }
                    }
                } footer: {
                    Text(onEditCode == nil ? "These settings change only this widget." : "These settings change only this widget. Edit Code makes a copy with these settings whose code you can change freely.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle(model.package.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { if model.save() { dismiss() } }.disabled(model.declarations.isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
        .task { if !model.loaded { model.load() } }
    }
}

private struct ScriptWidgetSettingRow: View {
    let setting: WidgetPackageSetting
    @ObservedObject var model: ScriptWidgetSettingsModel

    var body: some View {
        switch setting.type {
        case "toggle":
            Toggle(setting.title, isOn: model.binding(setting.key, fallback: false))
        case "choice":
            Picker(setting.title, selection: model.binding(setting.key, fallback: setting.options?.first?.value ?? "")) {
                ForEach(setting.options ?? [], id: \.value) { option in Text(option.title).tag(option.value) }
            }
        case "text":
            LabeledContent(setting.title) {
                TextField(setting.title, text: Binding(
                    get: { model.values[setting.key] as? String ?? "" },
                    set: { model.values[setting.key] = String($0.prefix(Int(setting.maxLength ?? Double(WidgetPackageSettings.defaultTextLength)))) }
                ), prompt: setting.placeholder.map { Text($0) })
                .multilineTextAlignment(.trailing)
                .labelsHidden()
            }
        case "number":
            ScriptWidgetNumberSettingRow(setting: setting, model: model)
        case "date":
            ScriptWidgetDateSettingRow(setting: setting, model: model)
        case "color":
            ColorPicker(setting.title, selection: Binding(
                get: { Color(scriptWidgetHex: model.values[setting.key] as? String) ?? .accentColor },
                set: { model.values[setting.key] = $0.scriptWidgetHex }
            ), supportsOpacity: false)
        case "place":
            ScriptWidgetPlaceSettingRow(setting: setting, model: model)
        case "calendar":
            ScriptWidgetCalendarSettingRow(setting: setting, model: model)
        default:
            EmptyView()
        }
    }
}

private struct ScriptWidgetNumberSettingRow: View {
    let setting: WidgetPackageSetting
    @ObservedObject var model: ScriptWidgetSettingsModel

    var body: some View {
        let minimum = setting.min ?? 0, maximum = setting.max ?? 1
        let step = setting.step ?? ((maximum - minimum) <= 100 && minimum.rounded() == minimum ? 1 : (maximum - minimum) / 100)
        let value = Binding<Double>(
            get: { (model.values[setting.key] as? NSNumber)?.doubleValue ?? minimum },
            set: { model.values[setting.key] = Swift.min(Swift.max($0, minimum), maximum) }
        )
        Stepper(value: value, in: minimum...maximum, step: step) {
            HStack {
                Text(setting.title)
                Spacer()
                Text(value.wrappedValue.formatted(.number.precision(.fractionLength(0...2)))).foregroundStyle(.secondary).monospacedDigit()
            }
        }
    }
}

private struct ScriptWidgetDateSettingRow: View {
    let setting: WidgetPackageSetting
    @ObservedObject var model: ScriptWidgetSettingsModel
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    var body: some View {
        let range = Self.formatter.date(from: "1900-01-01")!...Self.formatter.date(from: "2200-12-31")!
        let hasValue = model.values[setting.key] is String
        if hasValue {
            DatePicker(setting.title, selection: Binding(
                get: { (model.values[setting.key] as? String).flatMap(Self.formatter.date(from:)) ?? Date() },
                set: { model.values[setting.key] = Self.formatter.string(from: $0) }
            ), in: range, displayedComponents: .date)
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
        } else {
            Button("Choose \(setting.title)") { model.values[setting.key] = Self.formatter.string(from: Date()) }
        }
    }
}

private struct ScriptWidgetPlaceSettingRow: View {
    let setting: WidgetPackageSetting
    @ObservedObject var model: ScriptWidgetSettingsModel
    @State private var query = ""
    @State private var results: [ScriptWidgetWeatherCity] = []
    @State private var searching = false
    @State private var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(setting.title)
                Spacer()
                Text((model.values[setting.key] as? [String: Any])?["name"] as? String ?? "Not chosen").foregroundStyle(.secondary)
            }
            HStack {
                TextField("Find a city", text: $query)
                Button("Find") { Task { await search() } }
                    .disabled(searching || query.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
            }
            ForEach(results) { city in
                Button("\(city.name) · \(city.latitude, specifier: "%.2f"), \(city.longitude, specifier: "%.2f")") {
                    model.values[setting.key] = ["name": city.name, "latitude": city.latitude, "longitude": city.longitude]
                    results = []
                }
            }
            if let note { Text(note).font(.caption).foregroundStyle(.secondary) }
        }
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (2...80).contains(text.utf16.count) else { return }
        searching = true; note = nil
        defer { searching = false }
        do {
            let request = MKLocalSearch.Request(); request.naturalLanguageQuery = text; request.resultTypes = .address
            let response = try await MKLocalSearch(request: request).start()
            var seen = Set<String>()
            results = response.mapItems.prefix(5).compactMap { item in
                let coordinate = item.placemark.coordinate
                guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
                let name = String((item.placemark.locality ?? item.name ?? text).trimmingCharacters(in: .whitespacesAndNewlines).prefix(WidgetPackageSettings.maximumPlaceName))
                guard !name.isEmpty else { return nil }
                let city = ScriptWidgetWeatherCity(name: name, latitude: (coordinate.latitude * 100).rounded() / 100, longitude: (coordinate.longitude * 100).rounded() / 100)
                return seen.insert(city.id).inserted ? city : nil
            }
            if results.isEmpty { note = "No cities found." }
        } catch {
            note = "City search is unavailable."
        }
    }
}

private struct ScriptWidgetCalendarSettingRow: View {
    let setting: WidgetPackageSetting
    @ObservedObject var model: ScriptWidgetSettingsModel
    @State private var calendars: [(id: String, title: String)] = []

    var body: some View {
        Group {
            if calendars.isEmpty {
                LabeledContent(setting.title, value: "Allow Calendar access in System Access first")
            } else {
                Picker(setting.title, selection: Binding(
                    get: { model.values[setting.key] as? String ?? "" },
                    set: { model.values[setting.key] = $0.isEmpty ? NSNull() : $0 }
                )) {
                    Text("None").tag("")
                    ForEach(calendars, id: \.id) { calendar in Text(calendar.title).tag(calendar.id) }
                }
            }
        }
        .task {
            let status = EKEventStore.authorizationStatus(for: .event)
            if #available(iOS 17.0, macOS 14.0, *) {
                guard status == .fullAccess else { return }
            } else {
                guard status == .authorized else { return }
            }
            calendars = EKEventStore().calendars(for: .event)
                .map { (id: $0.calendarIdentifier, title: $0.title) }
                .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        }
    }
}

extension Color {
    init?(scriptWidgetHex text: String?) {
        guard let text, WidgetPackageSettings.validColor(text), let value = UInt32(text.dropFirst(), radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }

    var scriptWidgetHex: String {
        #if os(macOS)
        let color = NSColor(self).usingColorSpace(.sRGB) ?? NSColor.black
        let components = [color.redComponent, color.greenComponent, color.blueComponent]
        #else
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        UIColor(self).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let components = [red, green, blue]
        #endif
        return "#" + components.map { String(format: "%02X", Int((Swift.min(Swift.max($0, 0), 1) * 255).rounded())) }.joined()
    }
}
