//
//  AIConversationTurnsView.swift
//  ScriptWidget
//
//  The turns of an AI conversation, one under the other: the request, what
//  came of it, the version it made, and what to do when it did not work.
//  Used by the AI window and the editor's Copilot panel on the Mac, and by
//  the AI screen on iPhone and iPad.
//

import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import ImageIO
import CoreTransferable

struct AIConversationTurnsView: View {
    @ObservedObject var session: AIConversationSession
    /// False when no provider is set up or the widget can not be changed.
    let canSend: Bool
    /// Shows a piece of code with a title.
    let showCode: (String, String) -> Void

    var body: some View {
        ForEach(session.conversation.turns) { turn in
            if turn.isManualEdit == true {
                manualEdit(turn)
                    .id(turn.id)
            } else {
                turnView(turn)
                    .id(turn.id)
            }
        }
    }

    private func manualEdit(_ turn: AIConversationTurn) -> some View {
        // Two lines: side by side they do not fit the editor's narrow panel.
        VStack(alignment: .leading, spacing: 3) {
            Label("Code from the editor", systemImage: "pencil.line")
                .font(.caption)
                .foregroundStyle(.secondary)
            versionLine(turn)
        }
        .opacity(turn.isAbandoned ? 0.5 : 1)
    }

    @ViewBuilder
    private func turnView(_ turn: AIConversationTurn) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let images = session.turnImages[turn.id] {
                AIImageStrip(images: images).frame(maxWidth: .infinity, alignment: .trailing)
            }
            HStack {
                Spacer(minLength: 40)
                Text(turn.request)
                    .textSelection(.enabled)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.accentColor.opacity(0.16), in: .rect(cornerRadius: StudioDesign.cardCornerRadius))
            }
            VStack(alignment: .leading, spacing: 6) {
                turnOutcome(turn)
                if turn.usage.totalTokens > 0 {
                    Text("\(turn.usage.totalTokens) tokens")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .opacity(turn.isAbandoned ? 0.5 : 1)
    }

    @ViewBuilder
    private func turnOutcome(_ turn: AIConversationTurn) -> some View {
        switch turn.status {
        case .running:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(activityText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Stop", systemImage: "stop.circle") { session.cancel() }
                    .controlSize(.small)
                    .keyboardShortcut(".", modifiers: .command)
            }
            if !session.liveText.isEmpty {
                Text(Self.tail(of: session.liveText, lines: 8))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(8, reservesSpace: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Self.codeBackground.opacity(0.6), in: .rect(cornerRadius: 6))
                    .accessibilityLabel("Code being written")
            }
        case .succeeded:
            Text(turn.note ?? String(localized: "Done."))
                .textSelection(.enabled)
            if turn.repairs > 0 {
                // One key; its singular and plural forms are in Localizable.stringsdict.
                Label("Fixed automatically \(turn.repairs) times", systemImage: "wrench.and.screwdriver")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            versionLine(turn)
        case .unconverged:
            Label("This change did not run, so the widget was left as it was.", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            if let error = turn.errorSummary {
                Text(error)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
                    .textSelection(.enabled)
            }
            HStack {
                retryButton(turn, title: "Try Again")
                if let code = turn.failedSource, !code.isEmpty {
                    Button("Show Its Code") { showCode(String(localized: "Code That Did Not Run"), code) }
                        .controlSize(.small)
                }
            }
        case .failed:
            Label(turn.errorSummary ?? String(localized: "The AI provider could not complete the request."), systemImage: "wifi.exclamationmark")
                .foregroundStyle(.red)
                .textSelection(.enabled)
            retryButton(turn, title: "Retry")
        case .cancelled:
            Label("Stopped.", systemImage: "stop.circle")
                .foregroundStyle(.secondary)
            retryButton(turn, title: "Send Again")
        case .interrupted:
            Label("Interrupted when the app closed.", systemImage: "moon.zzz")
                .foregroundStyle(.secondary)
            retryButton(turn, title: "Send Again")
        }
    }

    @ViewBuilder
    private func versionLine(_ turn: AIConversationTurn) -> some View {
        if let version = session.conversation.version(turn.versionID) {
            let isCurrent = version.id == session.conversation.currentVersionID
            HStack(spacing: 8) {
                Label("Version \(version.number)", systemImage: isCurrent ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                if isCurrent {
                    Text("shown now")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Button("Go to This Version") { session.selectVersion(version.id) }
                        #if os(macOS)
                        .buttonStyle(.link)
                        #else
                        .buttonStyle(.borderless)
                        #endif
                        .font(.caption)
                        .disabled(session.isRunning)
                }
                if let parent = session.conversation.version(version.parentID) {
                    AIVersionChangesButton(title: String(localized: "Changes in Version \(version.number)"), old: parent.source, new: version.source)
                }
                if turn.isAbandoned {
                    Text("left behind")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func retryButton(_ turn: AIConversationTurn, title: LocalizedStringKey) -> some View {
        Button(session.turnImages[turn.id] == nil ? title : "Retry Text Only", systemImage: "arrow.clockwise") { session.retry(turnID: turn.id) }
            .controlSize(.small)
            .disabled(session.isRunning || !canSend)
    }

    private var activityText: String {
        switch session.activity {
        case .idle: return ""
        case .thinking: return String(localized: "Writing the widget…")
        case .running: return String(localized: "Running it…")
        case .repairing(let attempt, _): return String(localized: "It needs a fix. Fixing, attempt \(attempt) of \(session.attemptLimit)…")
        }
    }

    private static var codeBackground: Color {
        #if os(macOS)
        Color(nsColor: .textBackgroundColor)
        #else
        Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }

    private static func tail(of text: String, lines: Int) -> String {
        text.split(separator: "\n", omittingEmptySubsequences: false).suffix(lines).joined(separator: "\n")
    }
}

/// Shown above the message field when a conversation has grown heavy, with
/// the way out. Nothing is shown while the conversation is small.
struct AIConversationUsageNotice: View {
    let conversation: AIConversation
    /// Opens the conversation that continues from the current version.
    let onContinue: (AIConversation) -> Void

    var body: some View {
        if let advice = conversation.usageAdvice {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text(advice.message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if let next = conversation.continuedFromCurrentVersion() {
                    Button("Start New From Here") { onContinue(next) }
                        .font(.caption)
                        .controlSize(.small)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .accessibilityElement(children: .contain)
        }
    }
}


extension AIConversationSession {
    func referencePreview(colorScheme: ColorScheme) throws -> AIReferenceImage {
        guard let previewElement, let previewPackage else {
            throw AIClientError.upstream("There is no preview.")
        }
        let size = conversation.size.previewSize
        let context = ScriptWidgetElementContext(runtime: nil, debugMode: false,
            scriptName: "AI Preview", scriptParameter: "", package: previewPackage)
        let view = ScriptWidgetElementView(element: previewElement, context: context)
            .frame(width: size.width, height: size.height)
            .background(.background)
            .environment(\.colorScheme, colorScheme)
        let renderer = ImageRenderer(content: view)
        renderer.scale = min(2, 1024 / max(size.width, size.height))
        let bytes = NSMutableData()
        guard let image = renderer.cgImage,
              let writer = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil)
        else { throw AIClientError.upstream("Preview unavailable.") }
        CGImageDestinationAddImage(writer, image, nil)
        guard CGImageDestinationFinalize(writer) else { throw AIClientError.upstream("Preview unavailable.") }
        return try AIReferenceImage(data: bytes as Data)
    }
}

extension AIReferenceImage: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { file in
            try Self.read(file.file)
        }
    }
}

private struct AIImageStrip: View {
    let images: [AIReferenceImage]
    var remove: ((UUID) -> Void)?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(images) { image in
                if let source = CGImageSourceCreateWithData(image.jpeg as CFData, nil),
                   let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                       kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceThumbnailMaxPixelSize: 120
                   ] as CFDictionary) {
                    Image(thumbnail, scale: 2, label: Text("Reference image"))
                        .resizable().scaledToFit().frame(width: 48, height: 48)
                        .overlay(alignment: .topTrailing) {
                            if let remove {
                                Button { remove(image.id) } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .symbolRenderingMode(.palette).foregroundStyle(.white, .black)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove image")
                            }
                        }
                }
            }
        }
    }
}

struct AIImageComposer: View {
    @ObservedObject var session: AIConversationSession
    @State private var files = false
    @State private var photos = false
    @State private var photo: PhotosPickerItem?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Menu {
                    Button("Current Preview", systemImage: "rectangle.dashed") {
                        do { session.attach(try session.referencePreview(colorScheme: colorScheme)) }
                        catch { session.imageNotice = "The current preview could not be captured." }
                    }
                    .disabled(session.previewElement == nil)
                    Button("Photos", systemImage: "photo") { photos = true }
                    Button("Files", systemImage: "folder") { files = true }
                    #if os(macOS)
                    Button("Paste Image", systemImage: "clipboard") {
                        let board = NSPasteboard.general
                        guard let data = board.data(forType: .png) ?? board.data(forType: .tiff) else {
                            session.imageNotice = "Copy an image first."
                            return
                        }
                        prepare { try AIReferenceImage(data: data) }
                    }
                    #endif
                } label: {
                    Label("Attach Image", systemImage: "paperclip")
                }
                .fixedSize()
                .disabled(session.preparingImage || session.isRunning || session.draftImages.count >= AIReferenceImage.limit)
                if session.preparingImage { ProgressView().controlSize(.small) }
                Spacer(minLength: 0)
            }
            if let host = session.imageHost {
                AIImageStrip(images: session.draftImages, remove: session.removeImage)
                Text("Send to \(host) with this request and its automatic repairs. Requires a vision model.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .fileImporter(isPresented: $files, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result { prepare { try AIReferenceImage.read(url) } }
            if case .failure = result { session.imageNotice = "The image could not be opened." }
        }
        .photosPicker(isPresented: $photos, selection: $photo, matching: .images)
        .onChange(of: photo) { item in
            guard let item else { return }
            photo = nil
            prepare {
                guard let image = try await item.loadTransferable(type: AIReferenceImage.self)
                else { throw AIClientError.upstream("Unsupported image.") }
                return image
            }
        }
        .alert("Image attachment", isPresented: Binding(
            get: { session.imageNotice != nil }, set: { if !$0 { session.imageNotice = nil } }
        )) { Button("OK") {} } message: { Text(session.imageNotice ?? "") }
    }

    private func prepare(_ read: @escaping @Sendable () async throws -> AIReferenceImage) {
        session.preparingImage = true
        Task {
            defer { session.preparingImage = false }
            do {
                let image = try await Task.detached(priority: .userInitiated) { try await read() }.value
                session.attach(image)
            } catch {
                session.imageNotice = "Choose a readable image under 12 MB and 50 megapixels."
            }
        }
    }
}
