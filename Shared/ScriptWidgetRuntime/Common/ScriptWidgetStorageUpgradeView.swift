import SwiftUI
import WidgetKit

enum ScriptWidgetApplicationTestHost {
    static var simulatesUnavailableStorage: Bool {
#if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-simulateUnavailableSharedStorage")
#else
        return false
#endif
    }
    static var isActive: Bool {
#if DEBUG
        return ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil
            || NSClassFromString("XCTestCase") != nil
            || NSClassFromString("XCTest.XCTestCase") != nil
            || ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
#else
        return false
#endif
    }
}

@MainActor
final class ScriptWidgetStorageUpgradeModel: ObservableObject {
    private let service: ScriptWidgetStorageUpgradeService?
    @Published private(set) var fields: [ScriptWidgetLegacyStorageField] = []
    @Published private(set) var preview: ScriptWidgetStorageReviewPreview?
    @Published var selectedOwners = Set<String>()
    @Published private(set) var message: String?
    @Published private(set) var isError = false
    @Published private(set) var incompleteInventory = false

    init(service: ScriptWidgetStorageUpgradeService? = nil) {
        do { self.service = try service ?? .live() }
        catch { self.service = nil; message = error.localizedDescription; isError = true }
        if self.service != nil { reload() }
    }

    func reload() {
        guard let service else { return }
        do {
            fields = try service.fields()
            incompleteInventory = try !service.inventory().isComplete
            preview = nil; selectedOwners = []; message = nil; isError = false
        } catch { report(error) }
    }

    func show(_ field: ScriptWidgetLegacyStorageField) {
        guard let service else { return }
        preview = nil; selectedOwners = []
        do { preview = try service.preview(field: field.key); message = nil; isError = false }
        catch { report(error) }
    }

    func copySelection() {
        guard let service, let preview else { return }
        do {
            try service.copy(preview, to: selectedOwners)
            reload(); message = "Copies saved. The original record is still kept."
        } catch { report(error) }
    }

    func keep(_ field: ScriptWidgetLegacyStorageField) {
        guard let service else { return }
        do {
            try service.keepOriginal(field)
            reload(); message = "Original kept without copying."
        } catch { report(error) }
    }

    private func report(_ error: Error) {
        preview = nil; selectedOwners = []
        message = error.localizedDescription; isError = true
    }
}

struct ScriptWidgetStorageUpgradeView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: ScriptWidgetStorageUpgradeModel
    @State private var confirmingCopy = false
    @State private var keeping: ScriptWidgetLegacyStorageField?

    init(model: ScriptWidgetStorageUpgradeModel? = nil) {
        _model = StateObject(wrappedValue: model ?? ScriptWidgetStorageUpgradeModel())
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Choose which widgets receive a copy of older records. Your original values are kept.")
                    if model.incompleteInventory {
                        Text("Some library items may still be unavailable. Missing widgets are not treated as deleted.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let message = model.message {
                        Text(message).foregroundStyle(model.isError ? Color.red : Color.secondary)
                            .accessibilityIdentifier("storageReview.message")
                    }
                }
                Section("Records to Review") {
                    if model.fields.isEmpty && !model.isError {
                        Label("No records need review", systemImage: "checkmark.circle")
                    }
                    ForEach(model.fields, id: \.key) { field in
                        VStack(alignment: .leading, spacing: 8) {
                            Button { model.show(field) } label: {
                                Text(verbatim: field.key).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.borderless)
                            Button("Keep Original Without Copying") { keeping = field }
                                .font(.caption).buttonStyle(.borderless)
                        }
                        .padding(.vertical, 4)
                    }
                }
                if let preview = model.preview {
                    Section("Record Preview") {
                        Text("\(preview.legacy.valueType) · \(ByteCountFormatter.string(fromByteCount: Int64(preview.legacy.valueBytes), countStyle: .file))")
                            .font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: preview.text).font(.system(.caption, design: .monospaced))
                            .lineLimit(8).textSelection(.enabled)
                    }
                    Section("Copy to Widgets") {
                        if preview.candidates.isEmpty {
                            Text("No original widget was found for this record. You can keep the original without copying.")
                        }
                        ForEach(preview.candidates) { candidate in
                            Toggle(isOn: selection(candidate.id)) {
                                VStack(alignment: .leading) {
                                    Text(verbatim: candidate.owner.name)
                                    Text(verbatim: candidate.key).font(.caption).foregroundStyle(.secondary)
                                    if !candidate.canCopy {
                                        Text("Unavailable or exceeds the record limits").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .disabled(!candidate.canCopy)
                            .accessibilityLabel("Copy to \(candidate.owner.name)")
                        }
                        Button("Review Copies") { confirmingCopy = true }
                            .disabled(model.selectedOwners.isEmpty)
                            .accessibilityIdentifier("storageReview.copy")
                    }
                }
            }
            .navigationTitle("Review Older Records")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Refresh") { model.reload() } }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .alert("Copy This Record?", isPresented: $confirmingCopy) {
                Button("Copy") { model.copySelection() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("A copy will be saved to each selected widget. Changes made after this preview require another review. The original stays stored.")
            }
            .alert("Keep Original Without Copying?", isPresented: Binding(get: { keeping != nil }, set: { if !$0 { keeping = nil } }), presenting: keeping) { field in
                Button("Keep Original") { model.keep(field) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("No copy will be assigned to a widget. The original value stays stored and will not be deleted.")
            }
        }
    }

    private func selection(_ id: String) -> Binding<Bool> {
        Binding(get: { model.selectedOwners.contains(id) }, set: { value in
            if value { model.selectedOwners.insert(id) } else { model.selectedOwners.remove(id) }
        })
    }
}

@MainActor
final class ScriptWidgetLibraryLaunchModel: ObservableObject {
    static let shared = ScriptWidgetLibraryLaunchModel()
    nonisolated static let projectsChanged = Notification.Name("ScriptWidgetLibraryProjectsChanged")
    private let factory: @Sendable () throws -> ScriptWidgetApplicationLibraryService
    private let cacheOnOpen: Bool
    private let recoveryChoices: @Sendable () -> [ScriptWidgetLibraryChoice]
    private let recovery: @Sendable (ScriptWidgetLibraryChoice) throws -> ScriptWidgetLibrarySession
    private var attempted = false
    private var isDiscoveringRestoredPackages = false
    @Published private(set) var isBusy = false
    @Published private(set) var isReady = false
    @Published private(set) var isOffline = false
    @Published private(set) var selectionID = "opening"
    @Published private(set) var profileID: String?
    @Published private(set) var hasVisibleProjects = false
    @Published private(set) var selectedRootPath: String?
    @Published private(set) var choices: [ScriptWidgetLibraryChoice] = []
    @Published private(set) var message: String?

    init(cacheOnOpen: Bool = true, factory: @escaping @Sendable () throws -> ScriptWidgetApplicationLibraryService = { try .live() },
         recoveryChoices: @escaping @Sendable () -> [ScriptWidgetLibraryChoice] = { ScriptWidgetApplicationLibraryService.nativeChoices() },
         recovery: @escaping @Sendable (ScriptWidgetLibraryChoice) throws -> ScriptWidgetLibrarySession = { try ScriptWidgetApplicationLibraryService.reconnectLive($0) }) {
        self.factory = factory; self.cacheOnOpen = cacheOnOpen
        self.recoveryChoices = recoveryChoices; self.recovery = recovery
    }

    func openIfNeeded() async {
        guard !attempted else { return }
        await open()
    }

    func open() async {
        guard !isBusy else { return }
        attempted = true; isBusy = true; message = nil
        ScriptWidgetDiagnosticLog.shared.record(.libraryOpen, outcome: .started)
        let factory = self.factory
        defer { isBusy = false }
        do {
            let session = try await Task.detached(priority: .userInitiated) { try factory().open() }.value
            publish(session)
        } catch {
            ScriptWidgetDiagnosticLog.shared.record(.libraryOpen, outcome: .failure, error: error)
            report(error)
        }
    }

    /// Poll only while a native application scene is active. Failed or partial
    /// downloads and open editors are retried without replacing the current UI.
    func refreshRestoredPackages() async {
        guard !isBusy, !isDiscoveringRestoredPackages, isReady || isOffline else { return }
        isDiscoveringRestoredPackages = true
        defer { isDiscoveringRestoredPackages = false }
        let factory = self.factory
        do {
            let (session, changed) = try await Task.detached(priority: .utility, operation: {
                let service = try factory()
                if let refreshed = try service.refreshRestoredPackages() { return (refreshed, true) }
                return (try service.open(), false)
            }).value
            if !isBusy, changed || session.selection.activationID != selectionID || (session.sourceManager == nil) != isOffline {
                publish(session)
            }
        } catch {
            ScriptWidgetDiagnosticLog.shared.record(.restoredPackages, outcome: .failure, error: error)
            // Background discovery must not present transient download/lease
            // errors as a failed library switch. The next foreground scan retries.
        }
    }

    func loadChoices() async {
        let factory = self.factory
        let recoveryChoices = self.recoveryChoices
        choices = await Task.detached {
            do { return try factory().choices() }
            catch {
                ScriptWidgetDiagnosticLog.shared.record(.libraryChoices, outcome: .failure, error: error)
                return recoveryChoices().map { var choice = $0; choice.requiresRecovery = true; return choice }
            }
        }.value
        ScriptWidgetDiagnosticLog.shared.record(.libraryChoices, outcome: .success, facts: .init(available: !choices.isEmpty))
    }

    func refresh() async {
        guard !isBusy else { return }
        isBusy = true; message = nil
        ScriptWidgetDiagnosticLog.shared.record(.libraryRefresh, outcome: .started)
        defer { isBusy = false }
        let factory = self.factory
        do {
            let session = try await Task.detached(priority: .userInitiated) { try ScriptWidgetDiagnosticLog.capture(.libraryRefresh) { try factory().refresh() } }.value
            publish(session)
            ScriptWidgetDiagnosticLog.shared.record(.libraryRefresh, outcome: .success, facts: .init(iCloud: session.selection.profile.isUsingICloud))
        } catch { report(error) }
    }

    func choose(_ choice: ScriptWidgetLibraryChoice, reconnect: Bool = false) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true; message = nil
        ScriptWidgetDiagnosticLog.shared.record(.librarySelect, outcome: .started, facts: .init(iCloud: choice.isUsingICloud))
        defer { isBusy = false }
        let factory = self.factory
        let recovery = self.recovery
        do {
            let session = try await Task.detached(priority: .userInitiated) {
                try ScriptWidgetDiagnosticLog.capture(.librarySelect, facts: .init(iCloud: choice.isUsingICloud)) {
                    if reconnect {
                        let service: ScriptWidgetApplicationLibraryService?
                        do { service = try factory() } catch { service = nil }
                        if let service { return try service.reconnect(choice) }
                        return try recovery(choice)
                    }
                    return try factory().select(choice)
                }
            }.value
            publish(session)
            ScriptWidgetDiagnosticLog.shared.record(.librarySelect, outcome: .success, facts: .init(iCloud: choice.isUsingICloud))
            return true
        } catch { report(error); return false }
    }

    private func publish(_ session: ScriptWidgetLibrarySession) {
        // A user-initiated switch may have completed while discovery awaited I/O.
        guard (try? session.validate()) != nil else { return }
        let sameLibrary = profileID == session.selection.profile.id
        let refreshExistingProjects = sameLibrary && hasVisibleProjects && session.sourceManager != nil
        hasVisibleProjects = session.sourceManager != nil || (sameLibrary && hasVisibleProjects)
        profileID = session.selection.profile.id
        selectionID = session.selection.activationID
        selectedRootPath = session.selection.profile.path
        isOffline = session.sourceManager == nil
        isReady = !isOffline
        message = nil
        ScriptWidgetDiagnosticLog.shared.record(.libraryOpen, outcome: isOffline ? .offline : .success,
            facts: .init(iCloud: session.selection.profile.isUsingICloud))
        if refreshExistingProjects {
            NotificationCenter.default.post(name: Self.projectsChanged, object: nil)
        }
        if cacheOnOpen, let manager = session.sourceManager {
            Task.detached(priority: .utility) {
                manager.precacheAllScripts()
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    private func report(_ error: Error) {
        message = (error as? ScriptWidgetLibraryOpeningError)?.errorDescription
            ?? "The widget library could not be opened. Your original files and records are kept. Reconnect its storage and try again."
    }
}

struct ScriptWidgetLibrarySelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: ScriptWidgetLibraryLaunchModel
    @State private var reconnecting: ScriptWidgetLibraryChoice?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Each library keeps its own widgets and records. Choosing a library does not move or delete files.")
                    Text("Close all widget editors and stop Web Studio before changing libraries.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Widget Libraries") {
                    if model.choices.isEmpty {
                        Text("No storage is available. Check iCloud Drive or local storage, then try again.")
                    }
                    ForEach(model.choices) { choice in
                        Button {
                            if choice.requiresRecovery || !model.isReady { reconnecting = choice }
                            else { Task { if await model.choose(choice) { dismiss() } } }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: choice.isUsingICloud ? "icloud" : "internaldrive")
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(choice.title)
                                    if choice.requiresRecovery { Text("Reconnect Library").font(.caption).foregroundStyle(.secondary) }
                                    Text(choice.root.path).font(.caption).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                                    if !choice.isAvailable { Text("Unavailable").font(.caption).foregroundStyle(.secondary) }
                                }
                                if choice.root.path == model.selectedRootPath {
                                    Spacer()
                                    Image(systemName: "checkmark").accessibilityLabel("Selected library")
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .disabled(!choice.isAvailable || model.isBusy || model.isReady && !choice.requiresRecovery && choice.root.path == model.selectedRootPath)
                    }
                }
                Section {
                    Button("Refresh Selected Library") { Task { await model.refresh() } }
                        .disabled(model.isBusy)
                    Text("After adding widgets in Files or iCloud Drive, refresh to make them available. Close editors and stop Web Studio first.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ScriptWidgetDiagnosticSettingsSection()
                if let message = model.message { Section { Text(message).foregroundStyle(.red) } }
                if model.isBusy { ProgressView("Opening library…") }
            }
            .navigationTitle("Widget Library")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
            .task { await model.loadChoices() }
            .alert("Reconnect This Library?", isPresented: Binding(get: { reconnecting != nil }, set: { if !$0 { reconnecting = nil } }), presenting: reconnecting) { choice in
                Button("Reconnect Library") { Task { if await model.choose(choice, reconnect: true) { dismiss() } } }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Your files and previous records are kept. If recovery is needed, these files will open with separate records. Previous records will not be assigned automatically.")
            }
        }
    }
}

/// Shared startup surface. The application installs this before showing any
/// package/editor UI; tests can render it with a temporary, injected service.
struct ScriptWidgetLibraryLaunchView<Content: View>: View {
    @ObservedObject var model: ScriptWidgetLibraryLaunchModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingLibraries = false
    let content: () -> Content

    init(model: ScriptWidgetLibraryLaunchModel, @ViewBuilder content: @escaping () -> Content) {
        self.model = model; self.content = content
    }

    var body: some View {
        Group {
            if model.hasVisibleProjects {
                content().id(model.profileID).disabled(model.isBusy || model.isOffline)
                    .safeAreaInset(edge: .top, spacing: 0) {
                        if model.isOffline {
                            HStack {
                                Text("Your Library Is Offline").font(.subheadline)
                                Spacer()
                                Button("Try Again") { Task { await model.open() } }.disabled(model.isBusy)
                                Button {
                                    showingLibraries = true
                                } label: {
                                    Label("Choose Library", systemImage: "folder").labelStyle(.iconOnly)
                                }
                            }
                            .padding(12)
                            .background(.regularMaterial)
                        }
                    }
            } else if model.isBusy || model.message == nil && !model.isOffline {
                VStack(spacing: 14) {
                    ProgressView("Opening Widget Library…")
                    Text("Older records are upgraded without removing the originals.")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding(32)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: model.isOffline ? "icloud.slash" : "externaldrive.badge.exclamationmark").font(.largeTitle)
                    Text(model.isOffline ? "Your Library Is Offline" : "Library Unavailable").font(.title2.bold())
                    Text(model.isOffline ? "Reconnect its storage to edit widgets. Cached widgets can continue running." : (model.message ?? "Try opening your library again."))
                        .multilineTextAlignment(.center).foregroundStyle(.secondary)
                    Button("Try Again") { Task { await model.open() } }.buttonStyle(.borderedProminent)
                    Button("Choose Library") { showingLibraries = true }.buttonStyle(.bordered)
                    ScriptWidgetDiagnosticExportButton().buttonStyle(.bordered)
                    ScriptWidgetDiagnosticFeedbackButton().buttonStyle(.bordered)
                }.padding(32).frame(maxWidth: 560)
            }
        }
        .task(id: scenePhase) {
            await model.openIfNeeded()
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                await model.refreshRestoredPackages()
                ScriptWidgetCloudJSONView.refreshConnectedPackages()
                do { try await Task.sleep(nanoseconds: 3_000_000_000) }
                catch { return }
            }
        }
        .sheet(isPresented: $showingLibraries) { ScriptWidgetLibrarySelectionView(model: model) }
    }
}
