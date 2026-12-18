//
//  ScriptCodeRunnerView.swift
//  ScriptWidget
//
//  Created by everettjf on 2020/10/30.
//

import SwiftUI
struct ScriptCodePreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @SceneStorage("preview-size-type") private var widgetSizeType = 0
    
    @State private var isDebugMode = false
    @State private var scriptParameter = ""
    @State private var scriptParameterApplied = ""
    @State private var widgetRenderingMode = "fullColor"
    @State private var outputTab = 0
    @FocusState private var scriptParameterIsFocused: Bool
    
    @StateObject private var consoleData = ScriptCodePreviewConsoleDataObject()
  
    @StateObject private var state: ScriptCodePreviewDataObject
    
    @Binding var filePath: URL
    let showsCloseButton: Bool
    private let isEmbeddedInScrollView: Bool
    
    init(
        model: ScriptModel,
        filePath: Binding<URL>,
        showsCloseButton: Bool = true,
        isEmbeddedInScrollView: Bool = false
    ) {
        _filePath = filePath
        _state = StateObject(wrappedValue: ScriptCodePreviewDataObject(model: model, filePath: filePath.wrappedValue, widgetSizeType: 0, scriptParameter: ""))
        self.showsCloseButton = showsCloseButton
        self.isEmbeddedInScrollView = isEmbeddedInScrollView
    }

    var body: some View {
        content
            .onAppear {
                if widgetSizeType != 7 {
                    state.changeWidgetSizeType(widgetSizeType)
                }
            }
            .onChange(of: filePath) { value in
                if state.filePath != value {
                    state.changeFile(value)
                }
            }
    }
    
    var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            
            // Beside the editor the files are already listed above the code, so the strip is only shown
            // when the preview stands alone (the sheet, which is also the one with a close button).
            if showsCloseButton {
                ScriptPackageHorizontalFileView(model: state.model, currentFilePath: state.filePath) { file in
                    // preview refresh
                    print("change file : \(file.name)")
                    self.filePath = file.path
                    state.changeFile(file.path)
                }
                .padding(.bottom, 5)
            }

            if isEmbeddedInScrollView {
                embeddedControls
                previewPanel
            } else {
                previewPanel
                Form {
                    Section("Preview Settings") {
                        config
                    }
                    Section {
                        diagnostics
                    } header: {
                        Text("Diagnostics")
                    }
                }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
                .background(StudioDesign.groupedBackground)
            }
        }
        .background(StudioDesign.groupedBackground)
    }

    private var embeddedControls: some View {
        VStack(alignment: .leading, spacing: StudioDesign.standardSpacing) {
            VStack(alignment: .leading, spacing: StudioDesign.standardSpacing) {
                Text("Preview Settings")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                config
            }
            .studioCard()

            VStack(alignment: .leading, spacing: StudioDesign.compactSpacing) {
                Text("Diagnostics")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                diagnostics
            }
            .studioCard()
        }
        .padding(.vertical, StudioDesign.standardSpacing)
    }

    private var previewPanel: some View {
        Group {
            if widgetSizeType == 7 {
                ScriptCodeAllSizesPreview(
                    model: state.model,
                    filePath: state.filePath,
                    scriptParameter: scriptParameterApplied,
                    widgetRenderingMode: widgetRenderingMode,
                    isDebugMode: isDebugMode,
                    scrollAxes: isEmbeddedInScrollView ? .horizontal : [.horizontal, .vertical]
                )
            } else {
                let size = WidgetSizeHelper.size(Int32(widgetSizeType))
                if isEmbeddedInScrollView {
                    ViewThatFits(in: .horizontal) {
                        preview
                        ScrollView(.horizontal) { preview }
                    }
                    .frame(maxWidth: .infinity, minHeight: size.height + 48)
                    .background(Color(.secondarySystemGroupedBackground))
                } else {
                    WidgetPreviewViewport(canvas: size) { preview }
                        .background(Color(.secondarySystemGroupedBackground))
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Text(previewSizeLabel)
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
                .padding(8)
        }
    }

    @ViewBuilder private var diagnostics: some View {
        Picker("Output", selection: $outputTab) {
            Text("Problems").tag(0)
            Text("Console").tag(1)
        }
        .pickerStyle(.segmented)

        if outputTab == 0 {
            if let problem = state.lastErrorMessage {
                VStack(alignment: .leading, spacing: StudioDesign.compactSpacing) {
                    Label("Preview failed", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.red)
                    Text(problem)
                        .font(.footnote.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                .padding(.vertical, 4)
            } else {
                Label("No runtime problems", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        } else {
            ScriptCodePreviewConsoleView(data: consoleData, isEmbeddedInScrollView: isEmbeddedInScrollView)
                .frame(minHeight: isEmbeddedInScrollView ? nil : 120)
        }
    }

    var header: some View {
        HStack(spacing: StudioDesign.standardSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Widget Preview")
                    .font(.headline)
                Label(state.previewStatus, systemImage: state.lastErrorMessage == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(state.lastErrorMessage == nil ? Color.green : Color.red)
            }
            
            Spacer()
            
            if showsCloseButton {
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
        .accessibilityElement(children: .combine)
    }
    
    var preview: some View {
        ScriptWidgetElementView(
            element: state.rootElement,
            context: ScriptWidgetElementContext(
                runtime: state.runtime,
                debugMode: isDebugMode,
                scriptName: state.model.package.name,
                scriptParameter: self.scriptParameterApplied,
                package: state.model.package
            )
        )
        .frame(
            width: WidgetSizeHelper.size(Int32(self.widgetSizeType)).width,
            height: WidgetSizeHelper.size(Int32(self.widgetSizeType)).height
        )
        .background(Color(.systemBackground))
        .clipShape(.rect(cornerRadius: widgetSizeType == 5 ? (WidgetSizeHelper.size(Int32(widgetSizeType)).height / 2) : 16))
        .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
    }
    
    
    
    var config: some View {
        Group {
            if isEmbeddedInScrollView {
                LabeledContent {
                    sizePicker
                        .labelsHidden()
                        .pickerStyle(.menu)
                } label: {
                    Label("Preview Size", systemImage: "rectangle.resize")
                }
            } else {
                sizePicker
            }
            Toggle(isOn: $isDebugMode) {
                Label("Debug Borders", systemImage: "square.dashed")
            }

            Picker("Rendering Environment", selection: $widgetRenderingMode) {
                Text("Full Color").tag("fullColor")
                Text("Accented").tag("accented")
                Text("Vibrant").tag("vibrant")
            }
            .pickerStyle(.segmented)
            .onChange(of: widgetRenderingMode) { value in
                state.changeWidgetRenderingMode(value)
            }
            
            HStack(spacing: StudioDesign.compactSpacing) {
                TextField("Parameter", text: $scriptParameter)
                    .focused($scriptParameterIsFocused)
                    .submitLabel(.done)
                    .onSubmit(applyParameter)
                Button {
                    applyParameter()
                } label: {
                    Text("Apply")
                }
                .buttonStyle(.borderedProminent)
                .disabled(scriptParameter == scriptParameterApplied)
            }
        }
    }

    private var sizePicker: some View {
        Picker(selection: $widgetSizeType, label: Label("Preview Size", systemImage: "rectangle.resize")) {
            Text("Small").tag(0)
            Text("Medium").tag(1)
            Text("Large").tag(2)
            Text("ExtraLarge").tag(3)
            Text("AccessoryInline").tag(4)
            Text("AccessoryCircular").tag(5)
            Text("AccessoryRectangular").tag(6)
            Text("ExtraLargePortrait").tag(8)
            Text("All Sizes").tag(7)
        }
        .onChange(of: widgetSizeType) { value in
            print("preview size changed : \(value)")
            if value != 7 {
                state.changeWidgetSizeType(value)
            }
        }
    }

    private func applyParameter() {
        scriptParameterIsFocused = false
        scriptParameterApplied = scriptParameter
        state.changeWidgetParameter(scriptParameterApplied)
    }

    private var previewSizeLabel: String {
        if widgetSizeType == 7 { return "Small · Medium · Large · Extra Large · Portrait" }
        let size = WidgetSizeHelper.size(Int32(widgetSizeType))
        return "\(Int(size.width)) × \(Int(size.height))"
    }
    
    
    
}

// Keep the widget at its real layout size. Only the viewport participates
// in sheet and split-panel sizing, including a restored Extra Large selection.
private struct WidgetPreviewViewport<Content: View>: View {
    let canvas: CGSize
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            let scale = min(1, max(0, proxy.size.width - 16) / max(1, canvas.width),
                            max(0, proxy.size.height - 48) / max(1, canvas.height))
            content()
                .scaleEffect(scale)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .frame(minHeight: min(120, canvas.height + 48), idealHeight: canvas.height + 48,
               maxHeight: canvas.height + 48)
        .clipped()
    }
}

private struct ScriptCodeAllSizesPreview: View {
    let model: ScriptModel
    let filePath: URL
    let scriptParameter: String
    let widgetRenderingMode: String
    let isDebugMode: Bool
    let scrollAxes: Axis.Set

    var body: some View {
        ScrollView(scrollAxes) {
            HStack(alignment: .top, spacing: 20) {
                ForEach([0, 1, 2, 3, 8], id: \.self) { sizeType in
                    ScriptCodePreviewCard(
                        model: model,
                        filePath: filePath,
                        sizeType: sizeType,
                        scriptParameter: scriptParameter,
                        widgetRenderingMode: widgetRenderingMode,
                        isDebugMode: isDebugMode
                    )
                }
            }
            .padding(24)
        }
        .background(Color(.secondarySystemGroupedBackground))
        .frame(minHeight: 430)
        .accessibilityLabel("All widget sizes preview")
    }
}

private struct ScriptCodePreviewCard: View {
    @StateObject private var state: ScriptCodePreviewDataObject
    let filePath: URL
    let sizeType: Int
    let scriptParameter: String
    let widgetRenderingMode: String
    let isDebugMode: Bool

    init(model: ScriptModel, filePath: URL, sizeType: Int, scriptParameter: String, widgetRenderingMode: String, isDebugMode: Bool) {
        self.filePath = filePath
        self.sizeType = sizeType
        self.scriptParameter = scriptParameter
        self.widgetRenderingMode = widgetRenderingMode
        self.isDebugMode = isDebugMode
        _state = StateObject(wrappedValue: ScriptCodePreviewDataObject(
            model: model,
            filePath: filePath,
            widgetSizeType: sizeType,
            scriptParameter: scriptParameter,
            widgetRenderingMode: widgetRenderingMode
        ))
    }

    var body: some View {
        let size = WidgetSizeHelper.size(Int32(sizeType))
        VStack(spacing: 8) {
            Text(sizeTitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ScriptWidgetElementView(
                element: state.rootElement,
                context: ScriptWidgetElementContext(
                    runtime: state.runtime,
                    debugMode: isDebugMode,
                    scriptName: state.model.package.name,
                    scriptParameter: scriptParameter,
                    package: state.model.package
                )
            )
            .frame(width: size.width, height: size.height)
            .background(Color(.systemBackground))
            .clipShape(.rect(cornerRadius: 16))
            .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        }
        .onChange(of: scriptParameter) { value in
            state.changeWidgetParameter(value)
        }
        .onChange(of: widgetRenderingMode) { value in
            state.changeWidgetRenderingMode(value)
        }
        .onChange(of: filePath) { value in
            if state.filePath != value {
                state.changeFile(value)
            }
        }
    }

    private var sizeTitle: String {
        switch sizeType {
        case 0: return "Small"
        case 1: return "Medium"
        case 2: return "Large"
        case 3: return "Extra Large"
        case 8: return "Extra Large Portrait"
        default: return "Widget"
        }
    }
}

#Preview("Widget Preview") {
    ScriptCodePreviewView(model: globalScriptModel, filePath: .constant(URL(fileURLWithPath: "/Users/main.jsx")))
}

#Preview("Widget Preview · Dark") {
    ScriptCodePreviewView(model: globalScriptModel, filePath: .constant(URL(fileURLWithPath: "/Users/main.jsx")))
        .preferredColorScheme(.dark)
}
