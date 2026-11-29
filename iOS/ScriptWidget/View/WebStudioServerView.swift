import SwiftUI
import CoreImage.CIFilterBuiltins
import UIKit

struct WebStudioServerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @ObservedObject private var server = WebStudioServer.shared
    @State private var copiedValue: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    connectionCard
                    if server.isRunning { diagnosticsCard }
                    if let model = previewModel, let relativePath = server.previewRelativePath,
                       let fileURL = model.package.resolvedPackageURL(relativePath: relativePath) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Device Preview")
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            WebStudioPreview(model: model, fileURL: fileURL, revision: server.previewRevision)
                        }
                    } else if server.isRunning {
                        VStack(spacing: 12) {
                            Image(systemName: "laptopcomputer.and.iphone")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("Waiting for Web Studio").font(.headline)
                            Text("Open a widget in the browser to start its native preview.")
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, minHeight: 260)
                    }
                }
                .padding()
            }
            .navigationTitle("Web Studio")
            .onChange(of: scenePhase) { phase in
                if phase != .active { server.stop() }
            }
        }
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(server.isRunning ? "Web Studio is running" : "Edit from any computer", systemImage: server.isRunning ? "wifi" : "laptopcomputer")
                .font(.title3.weight(.semibold))
            if server.isRunning {
                Text("Keep this screen open, then visit this address from a computer on the same network:")
                    .foregroundStyle(.secondary)
                if let primaryURL = server.displayURLs.first {
                    HStack(alignment: .top, spacing: 16) {
                        WebStudioQRCodeView(value: primaryURL)
                            .frame(width: 132, height: 132)
                            .accessibilityLabel("QR code for Web Studio address")
                        VStack(alignment: .leading, spacing: 8) {
                            Text(primaryURL)
                                .font(.system(.body, design: .monospaced))
                                .textSelection(.enabled)
                            Button(copiedValue == primaryURL ? "Copied" : "Copy Address", systemImage: copiedValue == primaryURL ? "checkmark" : "doc.on.doc") {
                                copy(primaryURL)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                ForEach(server.displayURLs.dropFirst(), id: \.self) { url in
                    Button {
                        copy(url)
                    } label: {
                        Label(url, systemImage: copiedValue == url ? "checkmark" : "doc.on.doc")
                            .font(.system(.callout, design: .monospaced))
                    }
                }
                LabeledContent("Pairing code") {
                    Button {
                        copy(server.pairingCode)
                    } label: {
                        Label(server.pairingCode, systemImage: copiedValue == server.pairingCode ? "checkmark" : "doc.on.doc")
                            .font(.system(.title2, design: .monospaced).weight(.bold))
                    }
                    .accessibilityHint("Copies the pairing code")
                }
                LabeledContent("Connected browsers", value: "\(server.connectedClientCount)")
                Button("Stop Web Studio", role: .destructive) { server.stop() }
                    .buttonStyle(.bordered)
            } else {
                Text("Your browser edits code. This iPhone or iPad runs the native Widget preview.")
                    .foregroundStyle(.secondary)
                Button("Start Web Studio", systemImage: "play.fill") { server.start() }
                    .buttonStyle(.borderedProminent)
            }
            if let error = server.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
            }
            if let hint = server.connectionHint {
                Text(hint).font(.callout).foregroundStyle(.secondary)
                Button("Open Local Network Settings", systemImage: "gear") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
    }

    private var diagnosticsCard: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) {
                Text("If the computer cannot connect, confirm both devices use the same Wi-Fi, turn off VPN, and avoid guest networks that isolate clients.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Open Settings", systemImage: "gear") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    ShareLink(item: server.diagnosticReport) {
                        Label("Share Diagnostics", systemImage: "square.and.arrow.up")
                    }
                }
                if !server.logs.isEmpty {
                    Divider()
                    ForEach(server.logs.suffix(12)) { entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.message).font(.caption.monospaced())
                            Text(entry.date, style: .time).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(.top, 10)
        } label: {
            Label("Connection Help & Diagnostics", systemImage: "stethoscope")
                .font(.headline)
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
    }

    private func copy(_ value: String) {
        UIPasteboard.general.string = value
        copiedValue = value
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if copiedValue == value { copiedValue = nil }
        }
    }

    private var previewModel: ScriptModel? {
        guard let name = server.previewPackageName else { return nil }
        return sharedScriptManager.listScripts().first { $0.name == name }
    }
}

private struct WebStudioQRCodeView: View {
    let value: String

    var body: some View {
        if let image = qrImage {
            Image(uiImage: image)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
        } else {
            Image(systemName: "qrcode")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.secondary)
        }
    }

    private var qrImage: UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cgImage = CIContext(options: nil).createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

private struct WebStudioPreview: View {
    let model: ScriptModel
    let fileURL: URL
    let revision: Int
    @SceneStorage("preview-size-type") private var widgetSizeType = 0
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScriptCodePreviewView(
            model: model, filePath: .constant(fileURL), showsCloseButton: false, isEmbeddedInScrollView: true
        )
            .id(revision)
            .task(id: revision) { await publishSnapshot() }
    }

    /// Renders the widget itself for GET /api/v1/preview, composed like the
    /// real widget (root background as container background). Capturing the
    /// on-screen preview returned blank images: the capture view's host only
    /// contains the background, and the preview is often scrolled off-screen.
    @MainActor private func publishSnapshot() async {
        let sizeType = widgetSizeType == 7 ? 0 : widgetSizeType
        let sizeNames = [0: "small", 1: "medium", 2: "large", 3: "extraLarge", 4: "accessoryInline", 5: "accessoryCircular", 6: "accessoryRectangular", 8: "extraLargePortrait"]
        guard let source = model.package.readFile(fullPath: fileURL).0 else { return }
        let runtime = ScriptWidgetRuntime(package: model.package, environments: [
            "widget-size": sizeNames[sizeType] ?? "small",
            "widget-param": "",
            "widget-rendering-mode": "fullColor",
        ])
        let result = await Task.detached { runtime.executeJSXSyncForWidget(source) }.value
        guard !Task.isCancelled, let element = result.0 else { return }
        let size = WidgetSizeHelper.size(Int32(sizeType))
        let context = ScriptWidgetElementContext(runtime: runtime, debugMode: false, scriptName: model.package.name,
                                                 scriptParameter: "", package: model.package, containerBackgroundElement: element)
        let background = element.getPropString("background").map(ScriptWidgetAttributeColor.init) ?? ScriptWidgetAttributeColor()
        let content = ZStack {
            if let color = background.color { color } else if let gradient = background.gradient { gradient } else { Color(.systemBackground) }
            ScriptWidgetElementView(element: element, context: context)
        }
        .frame(width: size.width, height: size.height)
        .environment(\.colorScheme, colorScheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        guard let data = renderer.uiImage?.pngData() else { return }
        WebStudioServer.shared.updatePreviewSnapshot(data, revision: revision)
    }
}
