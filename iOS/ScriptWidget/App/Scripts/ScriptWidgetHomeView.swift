//
//  ScriptWidgetListView.swift
//  ScriptWidget
//
//  Created by everettjf on 2021/2/10.
//

import SwiftUI
import UIKit
import WidgetKit

enum ScriptWidgetProjectListState {
    case loading
    case ready([ScriptModel])
    case unavailable([ScriptModel])

    var models: [ScriptModel] {
        switch self {
        case .loading: []
        case .ready(let models), .unavailable(let models): models
        }
    }
}

class ScriptWidgetHomeViewDataObject : ObservableObject {
    public static let scriptCreateNotification = Notification.Name("ScriptWidgetHomeViewDataObjectNewScript")
    public static let scriptRenameNotification = Notification.Name("ScriptWidgetHomeViewDataObjectRenameScript")
    public static let scriptDeleteNotification = Notification.Name("ScriptWidgetHomeViewDataObjectDeleteScript")
    
    @Published private(set) var listState = ScriptWidgetProjectListState.loading
    var models: [ScriptModel] { listState.models }

    private let packages: any ScriptPackageListing
    private var observers: [NSObjectProtocol] = []
    private var reloadGeneration = 0
    
    init(packages: any ScriptPackageListing = DefaultScriptPackageRepository()) {
        self.packages = packages
        reload()
        
        let names = [
            Self.scriptCreateNotification,
            Self.scriptRenameNotification,
            Self.scriptDeleteNotification,
            GalleryInstaller.changedNotification,
            ScriptWidgetLibraryLaunchModel.projectsChanged,
            ScriptWidgetFork.createdNotification,
        ]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.reload()
            }
        }
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }
    
    func reload(attempt: Int = 0) {
        reloadGeneration += 1
        let generation = reloadGeneration
        DispatchQueue.global().async { [self] in
            let result = Result {
                try ScriptWidgetDiagnosticLog.capture(.projectList) { try packages.readScriptList() }
            }
            DispatchQueue.main.async {
                guard generation == self.reloadGeneration else { return }
                switch result {
                case .success(let items):
                    self.listState = .ready(items)
                case .failure:
                    self.listState = .unavailable(self.models)
                    if attempt < 2 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(1 << attempt)) { [weak self] in
                            guard let self, generation == self.reloadGeneration else { return }
                            self.reload(attempt: attempt + 1)
                        }
                    }
                }
            }
        }
    }
}

struct ScriptWidgetHomeView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @State private var isShowingSettings: Bool = false
    @State private var isShowingCreateGuide: Bool = false
    @State private var createTemplatePath: [String] = []
    @State private var isShowingWidgetGuide = false
    @State private var isShowingWebStudio = false
    @State private var searchText = ""

    @StateObject private var dataObject = ScriptWidgetHomeViewDataObject()

    @State private var selectedEditItem: ScriptModel?
    @State private var selectedShareItem: ScriptModel?
    @State private var selectedRecordItem: ScriptModel?
    @State private var selectedSettingsItem: ScriptModel?
    @State private var forkedItem: ScriptModel?
    @State private var isShowingFork = false
    @State private var duplicateFailure: String?
    @State private var selectedCloudItem: ScriptModel?
    @State private var selectedSystemItem: ScriptModel?
    @State private var selectedDeleteItem: ScriptModel?
    @State private var isShowingDeleteAlert = false
    @State private var selectedDeleteReceipt: ScriptWidgetStoragePublicationReceipt?
    @State private var isShowingDeleteFailedAlert = false
    
    private func duplicate(_ item: ScriptModel) {
        if case .failure(let error) = ScriptWidgetFork.duplicate(item.package) { duplicateFailure = error.localizedDescription }
    }

    var body: some View {
        NavigationSplitView {
            content
                .navigationSplitViewColumnWidth(min: 320, ideal: 380, max: 460)
                .fullScreenCover(item: $selectedEditItem, content: { item in
                    EditAttributesView(scriptModel: item) {
                        selectedEditItem = nil
                    }
                })
                .sheet(item: $selectedShareItem, content: { item in
                    // share
                    ActivityViewController(activityItems: sharedScriptManager.exportScriptItemsInTempPath(model: item))
                })
                .alert("Delete Widget?", isPresented: $isShowingDeleteAlert, presenting: selectedDeleteItem) { item in
                    Button("Delete", role: .destructive) {
                        if let receipt = selectedDeleteReceipt,
                           sharedScriptManager.deleteScript(packageName: item.name, expectedReceipt: receipt) {
                            NotificationCenter.default.post(name: ScriptWidgetHomeViewDataObject.scriptDeleteNotification, object: nil)
                        } else {
                            isShowingDeleteFailedAlert = true
                        }
                        selectedDeleteItem = nil
                        selectedDeleteReceipt = nil
                    }
                    Button("Cancel", role: .cancel) { }
                } message: { item in
                    Text("“\(item.name)” and its project files will be removed. This can’t be undone.")
                }
                .alert("Couldn’t Delete Widget", isPresented: $isShowingDeleteFailedAlert) {
                    Button("OK", role: .cancel) { }
                } message: {
                    Text(ScriptManager.deleteFailureMessage)
                }
                .sheet(item: $selectedSystemItem) { item in ScriptWidgetSystemAccessView(package: item.package) }
            .sheet(item: $selectedCloudItem) { item in ScriptWidgetCloudJSONView(package: item.package) }
                .sheet(item: $selectedSettingsItem) { item in
                    ScriptWidgetSettingsView(package: item.package) { copy in
                        forkedItem = copy
                        isShowingFork = true
                    }
                }
                .navigationDestination(isPresented: $isShowingFork) {
                    if let forkedItem {
                        ScriptCodeEditorView(mode: .editor, scriptModel: forkedItem)
                            .toolbar(.hidden, for: .tabBar)
                    }
                }
                .alert("Couldn’t Duplicate Widget", isPresented: Binding(get: { duplicateFailure != nil }, set: { if !$0 { duplicateFailure = nil } })) {
                    Button("OK", role: .cancel) { }
                } message: {
                    Text(duplicateFailure ?? "")
                }
                .sheet(item: $selectedRecordItem) { item in
                    ScriptWidgetRecordsView(package: item.package)
                }
                .navigationTitle("Widgets")
                .searchable(text: $searchText, prompt: "Search widgets")
                .toolbar {
                    ToolbarItem(placement: horizontalSizeClass == .regular ? .secondaryAction : .navigationBarLeading) {
                        Button(action: {
                            isShowingSettings = true
                        }) {
                            Label("Settings", systemImage: "gearshape")
                                .labelStyle(.iconOnly)
                        }
                        .sheet(isPresented: $isShowingSettings) {
                            SettingsView()
                        }
                    }

                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(action: {
                            createTemplatePath.removeAll()
                            isShowingCreateGuide = true
                        }) {
                            Label("Create", systemImage: "plus")
                                .labelStyle(.iconOnly)
                        }
                        .fullScreenCover(isPresented: $isShowingCreateGuide) {
                            CreateGuideView(templatePath: $createTemplatePath)
                        }
                    }

                    ToolbarItem(placement: .secondaryAction) {
                        Button {
                            isShowingWebStudio = true
                        } label: {
                            Label("Web Studio", systemImage: "laptopcomputer.and.iphone")
                        }
                    }

                    ToolbarItem(placement: .secondaryAction) {
                        Button {
                            isShowingWidgetGuide = true
                        } label: {
                            Label("Add Widget to Home Screen", systemImage: "rectangle.stack.badge.plus")
                        }
                    }

                    ToolbarItem(placement: .secondaryAction) {
                        Button {
                            dataObject.reload()
                            WidgetCenter.shared.reloadAllTimelines()
                        } label: {
                            Label("Refresh Widgets", systemImage: "arrow.clockwise")
                        }
                    }
                }
                .sheet(isPresented: $isShowingWidgetGuide) {
                    WidgetSetupGuideView()
                }
#if DEBUG
                .onAppear {
                    // QA: the native preview snapshot is captured only while the
                    // Web Studio screen is visible.
                    if ProcessInfo.processInfo.arguments.contains("-WebStudioAutoStart") {
                        isShowingWebStudio = true
                    }
                }
#endif
                .fullScreenCover(isPresented: $isShowingWebStudio, onDismiss: {
                    WebStudioServer.shared.stop()
                }) {
                    WebStudioServerView()
                        .overlay(alignment: .topTrailing) {
                            Button("Close", systemImage: "xmark") {
                                isShowingWebStudio = false
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.bordered)
                            .padding()
                            .accessibilityLabel("Close Web Studio")
                        }
                }
        } detail: {
            HomeHelloView()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { dataObject.reload() }
        }
#if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-storeScreenshotGallery") {
                isShowingCreateGuide = true
            }
        }
#endif
    }
    
    @ViewBuilder
    var content: some View {
        if case .loading = dataObject.listState {
            ProgressView("Loading Widgets…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if case .unavailable(let models) = dataObject.listState, models.isEmpty {
            VStack(spacing: StudioDesign.standardSpacing) {
                Text("Couldn’t Load Widgets").font(.headline)
                Button("Try Again") { dataObject.reload() }.buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if case .ready(let models) = dataObject.listState, models.isEmpty && searchText.isEmpty {
            EmptyListBackgroundView()
        } else if filteredModels.isEmpty {
            VStack(spacing: StudioDesign.standardSpacing) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.title.weight(.medium))
                    .foregroundStyle(.tint)
                    .frame(width: 56, height: 56)
                    .background(.tint.opacity(0.12), in: .rect(cornerRadius: StudioDesign.cardCornerRadius))
                    .accessibilityHidden(true)
                Text("No Results for “\(searchText)”")
                    .font(.headline)
                Text("Try a different widget name.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Clear Search") {
                    searchText = ""
                }
                .buttonStyle(.bordered)
            }
            .multilineTextAlignment(.center)
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(StudioDesign.groupedBackground)
        } else {
            List {
                Section {
                    ForEach(filteredModels) { item in
                        NavigationLink(destination:
                                        ScriptCodeEditorView(mode: .editor, scriptModel: item)
                                        .toolbar(.hidden, for: .tabBar)
                        ) {
                            WidgetRowView(model: item)
                        }
                        .contextMenu {
                            if ScriptWidgetSettingsView.isAvailable(for: item.package) {
                                Button { selectedSettingsItem = item } label: { Label("Settings", systemImage: "slider.horizontal.3") }
                            }
                            if ScriptWidgetSystemAccessView.supports(item.package) {
                                Button("System Access", systemImage: "hand.raised") { selectedSystemItem = item }
                            }
                            if item.package.readManifest()?.permissions.contains(.icloud) == true {
                                Button("iCloud Data", systemImage: "icloud") { selectedCloudItem = item }
                            }
                            if (try? ScriptWidgetRecordKind.load(package: item.package)) != nil {
                                Button { selectedRecordItem = item } label: { Label("Records & Configuration", systemImage: "list.bullet.rectangle") }
                            }
                            Button { duplicate(item) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            if ScriptWidgetSettingsView.isAvailable(for: item.package) {
                                Button { selectedSettingsItem = item } label: { Label("Settings", systemImage: "slider.horizontal.3") }.tint(.indigo)
                            }
                            if (try? ScriptWidgetRecordKind.load(package: item.package)) != nil {
                                Button { selectedRecordItem = item } label: { Label("Records", systemImage: "list.bullet.rectangle") }.tint(.teal)
                            }
                        }
                        .swipeActions(allowsFullSwipe: false) {
                            Button {
                                self.selectedShareItem = item
                            } label: {
                                Label("Share", systemImage: "square.and.arrow.up")
                            }
                            .tint(.blue)

                            Button {
                                self.selectedEditItem = item
                            } label: {
                                Label("Edit", systemImage: "pencil.circle")
                            }
                            .tint(StudioDesign.gold)

                            Button {
                                duplicate(item)
                            } label: {
                                Label("Duplicate", systemImage: "plus.square.on.square")
                            }
                            .tint(StudioDesign.coral)

                            Button(role: .destructive) {
                                self.selectedDeleteItem = item
                                self.selectedDeleteReceipt = sharedScriptManager.deletionReceipt(packageName: item.name)
                                self.isShowingDeleteAlert.toggle()
                            } label: {
                                Label("Delete", systemImage: "trash.fill")
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("My Widgets")
                        Spacer()
                        Text("\(filteredModels.count)")
                            .monospacedDigit()
                    }
                } footer: {
                    if case .unavailable = dataObject.listState {
                        Text("Showing the last loaded list. Pull to refresh.")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(StudioDesign.groupedBackground)
            .refreshable {
                dataObject.reload()
                WidgetCenter.shared.reloadAllTimelines()
            }
            
        }
    }

    private var filteredModels: [ScriptModel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return dataObject.models }
        return dataObject.models.filter {
            $0.name.localizedCaseInsensitiveContains(query)
        }
    }
}

#Preview("Studio") {
    ScriptWidgetHomeView()
}
