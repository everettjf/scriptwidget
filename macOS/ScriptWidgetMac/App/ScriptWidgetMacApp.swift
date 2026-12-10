//
//  ScriptWidgetMacApp.swift
//  Shared
//
//  Created by everettjf on 2022/1/14.
//

import SwiftUI
import AppKit
import WidgetKit
import AppIntents

struct ScriptWidgetAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RunScriptWidgetActionIntent(),
            phrases: [
                "Run \(\.$action) in \(.applicationName)",
                "Use \(\.$action) with \(.applicationName)",
            ],
            shortTitle: "Run Widget Action",
            systemImageName: "play.square"
        )
    }
}

@main
struct ScriptWidgetMacApp: App {
    @ObservedObject private var aiStorefront = AIStorefront.shared
    @FocusedValue(\.studioEditorTarget) private var editorTarget


    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate;

    init() {
        AppDelegate.openDesktopTool = { DesktopToolsWindow.shared.show($0) }
        AppDelegate.hasFloatingPet = { DesktopToolsWindow.shared.hasFloatingPet }
        ScriptWidgetSystemServices.startLifecycle()
        #if DEBUG
        ScriptWidgetCutoverProcessProbe.runIfRequested()
        #endif
        ScriptWidgetPrecompiler.install()
    }

    var body: some Scene {
        WindowGroup {
            if let outputDirectory = BatchPreviewConfiguration.outputDirectory {
                BatchPreviewView(outputDirectory: outputDirectory)
            } else {
                Group {
                    if ScriptWidgetApplicationTestHost.isActive {
                        ContentView()
                    } else {
                        ScriptWidgetLibraryLaunchView(model: .shared) {
                            ContentView().task { await registerWidgetPushSubscriptions() }
                        }
                    }
                }
                    .modifier(CalendarAccessPresentationModifier())
                    // SwiftUI hands scriptwidget:// links to the scene, not to
                    // AppDelegate.application(_:open:), so Desktop Tools links are
                    // routed here too, and an open Studio window takes the link
                    // instead of a new one opening for every widget tap.
                    .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                    .onOpenURL { url in
                        if let destination = DesktopToolDestination(url: url) {
                            AppDelegate.openDesktopTool(destination)
                        }
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)
                        .merge(with: NotificationCenter.default.publisher(for: .NSCalendarDayChanged))) { _ in
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                    .frame(minWidth: 980, minHeight: 620)
            }
        }
        .defaultPosition(.center)
        .defaultSize(width: 1180, height: 760)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified)
        .commands {
            DataSourceLabCommands()

            CommandGroup(after: .newItem) {
                Button("Desktop Tools…") { DesktopToolsWindow.shared.show(.launcher) }

                if aiStorefront.allowsAI {
                    Button("Generate Widget with AI...") {
                        NotificationCenter.default.post(name: AIGenerateWindowView.openRequestNotification, object: nil)
                    }.keyboardShortcut("n", modifiers: [.command, .shift])

                    Button("Manage Skills...") {
                        NotificationCenter.default.post(name: SkillManagerOpenRequest.notification, object: nil)
                    }.keyboardShortcut("k", modifiers: [.command, .shift])
                }

                Button(aiStorefront.allowsAI ? "Widget & Skills Gallery..." : "Widget Gallery...") {
                    NotificationCenter.default.post(name: GalleryOpenRequest.notification, object: nil)
                }.keyboardShortcut("g", modifiers: [.command, .shift])

                Button("Save") {
                    guard let editorTarget else { return }
                    EditorService.save(target: editorTarget) { _ in }
                }.keyboardShortcut("s")
                .disabled(editorTarget == nil)

                Button("Run") {
                    NotificationCenter.default.post(name: PreviewService.updateNotification, object: nil, userInfo: nil)
                }.keyboardShortcut("r")

                Button("Open Scripts Directory") {
                    MacKitUtil.revealInFinder(sharedScriptManager.scriptDirectory.path)
                }.keyboardShortcut("o")

                Button("Update iCloud Scripts") {
                    sharedScriptManager.requestUpdateICloudScripts()
                }.keyboardShortcut("u")
            }

            CommandGroup(replacing: .help) {
                Button("Five-Minute Tutorial...") {
                    NotificationCenter.default.post(name: MacOnboardingOpenRequest.notification, object: nil)
                }.keyboardShortcut("?", modifiers: [.command, .shift])

                Divider()

                Button("Discord") {
                    NSWorkspace.shared.open(URL(string: "https://discord.gg/eGzEaP6TzR")!)
                }
                AtomSproutFeedbackEmailButton(appName: "ScriptWidget")
                Button("Developer") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/everettjf")!)
                }
                Button("Help") {
                    NSWorkspace.shared.open(URL(string: "https://atomsprout.com/scriptwidget")!)
                }
                Button("More Apps") {
                    NSWorkspace.shared.open(URL(string: "https://atomsprout.com")!)
                }
            }
        }

        Window("Data Source Lab", id: "data-source-lab") {
            DataSourceLabView()
        }
        .defaultPosition(.center)
        .defaultSize(width: 1080, height: 700)

        Settings {
            ScriptWidgetMacSettingsView()
        }
    }

    private func registerWidgetPushSubscriptions() async {
        guard let pushInfo = await WidgetCenter.shared.currentPushInfo,
              let widgets = try? await WidgetCenter.shared.currentConfigurations() else { return }
        let packageNames = Set(widgets.compactMap {
            $0.widgetConfigurationIntent(of: ScriptWidgetAppIntent.self)?.Script
        })
        for packageName in packageNames {
            ScriptWidgetPushRegistration.register(
                token: pushInfo.token,
                package: sharedScriptManager.getScriptPackage(packageName: packageName)
            )
        }
    }
}

private enum BatchPreviewConfiguration {
    static var outputDirectory: URL? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flagIndex = arguments.firstIndex(of: "--render-template-previews"),
              arguments.indices.contains(flagIndex + 1) else { return nil }
        return URL(fileURLWithPath: arguments[flagIndex + 1], isDirectory: true)
    }
}

private struct BatchPreviewView: View {
    let outputDirectory: URL
    @State private var status = "Preparing template previews…"

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(status)
                .font(.headline)
            Text(outputDirectory.path)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(32)
        .frame(width: 520, height: 180)
        .task {
            await renderAllTemplates()
        }
    }

    @MainActor
    private func renderAllTemplates() async {
        do {
            try FileManager.default.createDirectory(
                at: outputDirectory,
                withIntermediateDirectories: true
            )
            let models = ScriptManager.listBundleScripts(bundle: "Script", relativePath: "template")
            var failures: [String] = []

            for (index, model) in models.enumerated() {
                status = "Rendering \(index + 1) of \(models.count): \(model.name)"
                await Task.yield()

                let sizeType = preferredSizeType(for: model)
                let output = ScriptCodeRunnerDataObject.render(
                    package: model.package,
                    widgetSizeType: sizeType,
                    scriptParameter: ""
                )
                if let error = output.errorMessage {
                    failures.append("\(model.name): \(error.replacingOccurrences(of: "\n", with: " "))")
                }

                let size = PreviewWidgetSize.size(sizeType)
                let view = ScriptWidgetElementView(
                    element: output.rootElement,
                    context: ScriptWidgetElementContext(
                        runtime: output.runtime,
                        debugMode: false,
                        scriptName: model.name,
                        scriptParameter: "",
                        package: model.package
                    )
                )
                .frame(width: size.width, height: size.height)
                .clipShape(.rect(cornerRadius: 12))

                guard let image = view.snapshot() else {
                    failures.append("\(model.name): snapshot failed")
                    continue
                }
                let filename = model.name.replacingOccurrences(of: "/", with: "-") + ".png"
                MacKitUtil.saveImage(image, atUrl: outputDirectory.appendingPathComponent(filename))
            }

            let report = failures.isEmpty ? "OK\n" : failures.joined(separator: "\n") + "\n"
            try report.write(
                to: outputDirectory.appendingPathComponent("render-report.txt"),
                atomically: true,
                encoding: .utf8
            )
            status = failures.isEmpty ? "Rendered \(models.count) templates" : "Rendered with \(failures.count) failures"
        } catch {
            status = "Batch render failed: \(error.localizedDescription)"
        }

        try? await Task.sleep(for: .milliseconds(500))
        NSApplication.shared.terminate(nil)
    }

    private func preferredSizeType(for model: ScriptModel) -> Int {
        let largeTemplates: Set<String> = [
            "Daily Command Center", "Family Command Board", "Monthly Budget Planner",
            "Travel Day Dashboard", "Wellness Dashboard"
        ]
        if largeTemplates.contains(model.name) { return 2 }

        let mediumTemplates: Set<String> = [
            "Animation Clock", "Battery & Brightness", "Datetime Current", "Datetime Timezone",
            "Device Battery Percent", "Health Steps Ring", "Live Activity Demo", "Local Weather (Location)",
            "Location Snapshot", "Meeting Countdown", "New Episode Tracker", "Open Link",
            "Packing Checklist", "Personal Dashboard", "Plant Care", "Pomodoro Focus",
            "Quick Launcher", "Reading Goal", "Savings Goal", "Shape", "Sleep Schedule",
            "Study Tracker", "Sunrise & Sunset", "System Insights", "System Status Panel",
            "Text Today Week", "Weekly Planner"
        ]
        if mediumTemplates.contains(model.name) { return 1 }
        return 0
    }
}

private struct ScriptWidgetMacSettingsView: View {
    @ObservedObject private var aiStorefront = AIStorefront.shared
    @State private var showingStorageReview = false
    @State private var showingLibraries = false
    var body: some View {
        TabView {
            if aiStorefront.allowsAI {
                SettingAIView()
                    .tabItem {
                        Label("AI", systemImage: "sparkles")
                    }
            }

            NavigationStack { ScriptWidgetActionDirectoryView() }
                .frame(minWidth:520,minHeight:400)
                .tabItem { Label("Widget Actions",systemImage:"play.square") }

            Form {
                ScriptWidgetDiagnosticSettingsSection()
                Section("Widget Library") {
                    Button("Choose Widget Library") { showingLibraries = true }
                }
                Section("Calendar") { CalendarAccessSettingsView() }
                Section("Reminders") { RemindersAccessSettingsView() }
                Section("Photos") { PhotosAccessSettingsView() }
                Section("Music") { ScriptWidgetMusicAccessSettingsView() }
                if sharedScriptManager.storageContext != nil {
                    Section("Records") { Button("Review Older Records") { showingStorageReview = true } }
                }
            }
            .sheet(isPresented: $showingLibraries) { ScriptWidgetLibrarySelectionView(model: .shared).frame(minWidth: 540, minHeight: 420) }
            .sheet(isPresented: $showingStorageReview) { ScriptWidgetStorageUpgradeView().frame(minWidth: 540, minHeight: 580) }
            .formStyle(.grouped)
            .frame(minWidth: 520, minHeight: 320)
            .tabItem { Label("Data Access", systemImage: "lock.shield") }

            NavigationStack { ScriptWidgetServiceAccountsView() }
                .frame(minWidth: 540, minHeight: 480)
                .tabItem { Label("Services", systemImage: "person.crop.circle.badge.checkmark") }

            Form {
                Section("More Apps") {
                    Link(destination: URL(string: "https://atomsprout.com/grapecompare/")!) {
                        Label("GrapeCompare", systemImage: "arrow.left.arrow.right")
                    }
                    Link(destination: URL(string: "https://apps.apple.com/us/app/startmyapp-fast-app-launch/id6753610893")!) {
                        Label("LaunchDeck", systemImage: "bolt")
                    }
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 520, minHeight: 320)
            .tabItem {
                Label("More Apps", systemImage: "square.grid.2x2")
            }
        }
    }
}
