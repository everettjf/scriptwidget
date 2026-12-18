//
//  AgentLoop.swift
//  ScriptWidget
//
//  Core generate → run → fix loop. Stateless; owned by AIGenerateSession.
//

import Foundation

enum AgentLoopOutcome {
    case succeeded(jsx: String, element: ScriptWidgetRuntimeElement, usage: AITokenUsage)
    case exhausted(lastJSX: String?, lastError: String?, usage: AITokenUsage)
    case cancelled(usage: AITokenUsage)
    case failed(message: String, usage: AITokenUsage)
}

enum AgentLoopEvent {
    case thinking(iteration: Int)
    case produced(iteration: Int, jsx: String)
    case running(iteration: Int)
    case ranFailed(iteration: Int, errorSummary: String, logs: [String])
    case ranSucceeded(iteration: Int)
    case tokensUsed(AITokenUsage)  // incremental
    /// The model's one-sentence account of its change; conversation turns only.
    case note(String)
    /// The reply so far, while it is being written; conversation turns only.
    case partial(String)
    /// Hosts the candidate about to run declares it contacts; conversation turns only.
    case declared([String])
}

/// How a conversation about an existing widget sets up its sandbox: with the
/// widget's files, and with the widget's own permissions.
struct AgentSandboxSetup {
    /// The widget's folder; its files are copied in before the first run.
    let seedDirectory: URL
    /// The widget's manifest. nil means a legacy package: the candidate runs
    /// without widget.json, as that widget does.
    let baseManifest: WidgetPackageManifest?

    /// The manifest a candidate runs with: the widget's own, plus the network
    /// permission for the hosts the candidate declares.
    func manifest(declaring domains: [String]) -> WidgetPackageManifest? {
        guard var manifest = baseManifest else { return nil }
        guard !domains.isEmpty else { return manifest }
        if !manifest.permissions.contains(.network) { manifest.permissions.append(.network) }
        for domain in domains where !manifest.networkDomains.contains(domain) {
            manifest.networkDomains.append(domain)
        }
        return manifest
    }
}

struct AgentLoopRequest {
    enum Mode {
        case fresh(userDescription: String)
        case refine(currentCode: String, refineInstruction: String)
        case copilot(currentCode: String, instruction: String, runtimeDiagnostic: String?)
        /// One turn of a saved conversation; see AIConversationSession.
        case turn(AITurnContext)
    }
    let mode: Mode
    let size: AIWidgetSize
    let settings: AISettings
    let maxIterations: Int
    /// Only for a conversation about an existing widget.
    var sandbox: AgentSandboxSetup? = nil
}

final class AgentLoop {
    typealias EventHandler = @MainActor (AgentLoopEvent) -> Void

    private let client: AIClient
    private let bridge: AgentRuntimeBridge

    init(client: AIClient = .shared, bridge: AgentRuntimeBridge = .shared) {
        self.client = client
        self.bridge = bridge
    }

    static func iterationLimit(for request: AgentLoopRequest) -> Int {
        let providerLimit = request.settings.providerKind == .applePrivateCloudCompute ? 3 : request.maxIterations
        return max(1, min(request.maxIterations, providerLimit))
    }

    func run(_ request: AgentLoopRequest, onEvent: @escaping EventHandler) async -> AgentLoopOutcome {
        var cumulativeUsage = AITokenUsage.zero

        let systemMessage = AIMessage(role: .system, content: PromptBuilder.systemPrompt(reference: AIReferenceSnapshotLoader.load()))
        let firstUserMessage: AIMessage
        var latestCode: String?

        switch request.mode {
        case .fresh(let description):
            firstUserMessage = AIMessage(role: .user, content: PromptBuilder.userPromptFirst(userDescription: description, size: request.size))
            latestCode = nil
        case .refine(let currentCode, let instruction):
            firstUserMessage = AIMessage(role: .user, content: PromptBuilder.userPromptRefine(currentCode: currentCode, refineInstruction: instruction))
            latestCode = currentCode
        case .copilot(let currentCode, let instruction, let runtimeDiagnostic):
            firstUserMessage = AIMessage(
                role: .user,
                content: PromptBuilder.userPromptCopilot(
                    currentCode: currentCode,
                    instruction: instruction,
                    runtimeDiagnostic: runtimeDiagnostic
                )
            )
            latestCode = currentCode
        case .turn(let context):
            firstUserMessage = AIMessage(role: .user, content: PromptBuilder.userPromptTurn(context), images: context.images)
            latestCode = context.currentCode
        }
        let isTurn: Bool
        if case .turn = request.mode { isTurn = true } else { isTurn = false }

        let package: ScriptWidgetPackage
        do {
            package = try bridge.makeSandboxPackage()
        } catch {
            return .failed(message: error.localizedDescription, usage: cumulativeUsage)
        }
        defer { bridge.cleanupSandboxPackage(package) }
        if let sandbox = request.sandbox, !bridge.seed(package, from: sandbox.seedDirectory) {
            return .failed(
                message: "This widget has too many or too large files to try changes on a copy.",
                usage: cumulativeUsage
            )
        }

        var lastError: String?
        var lastLogs: [String] = []

        // PCC has a per-person daily quota. Bound repair attempts so a single
        // difficult widget cannot unexpectedly consume the day's allowance.
        let iterationLimit = Self.iterationLimit(for: request)

        for iteration in 1...iterationLimit {
            if Task.isCancelled {
                return .cancelled(usage: cumulativeUsage)
            }

            await onEvent(.thinking(iteration: iteration))

            let messages: [AIMessage]
            if let previous = latestCode, iteration > 1, let errMsg = lastError {
                messages = [
                    systemMessage,
                    firstUserMessage,
                    AIMessage(role: .assistant, content: previous),
                    AIMessage(role: .user, content: PromptBuilder.userPromptFix(
                        previousCode: previous, errorSummary: errMsg, recentLogs: lastLogs
                    ) + (isTurn ? PromptBuilder.turnRepairSuffix : "")),
                ]
            } else {
                messages = [systemMessage, firstUserMessage]
            }

            let chatResult: AIChatResult
            do {
                if isTurn {
                    chatResult = try await client.chatStream(messages: messages, settings: request.settings) { text in
                        await onEvent(.partial(text))
                    }
                } else {
                    chatResult = try await client.chat(messages: messages, settings: request.settings)
                }
            } catch {
                if Task.isCancelled { return .cancelled(usage: cumulativeUsage) }
                return .failed(message: error.localizedDescription, usage: cumulativeUsage)
            }

            cumulativeUsage = cumulativeUsage + chatResult.usage
            await onEvent(.tokensUsed(cumulativeUsage))

            if Task.isCancelled {
                return .cancelled(usage: cumulativeUsage)
            }

            let jsx: String
            var manifest: WidgetPackageManifest?
            var declarationError: String?
            if isTurn {
                let reply = PromptBuilder.parseTurnReply(chatResult.content)
                // A reply written as edit blocks changes the code the model was
                // shown last: the current version, or its own failed attempt.
                do {
                    if let edits = try AISourceEdits.parse(chatResult.content) {
                        guard let base = latestCode, !base.isEmpty else {
                            throw AISourceEdits.Failure(reason: "there is no current code to change")
                        }
                        jsx = try AISourceEdits.apply(edits, to: base)
                    } else {
                        jsx = reply.code
                    }
                } catch {
                    let reason = (error as? AISourceEdits.Failure)?.reason ?? "they could not be read"
                    let summary = "The edit blocks could not be applied: \(reason). Reply with the full widget code instead."
                    if let note = reply.note { await onEvent(.note(note)) }
                    lastError = summary
                    lastLogs = []
                    await onEvent(.ranFailed(iteration: iteration, errorSummary: summary, logs: []))
                    continue
                }
                if let note = reply.note { await onEvent(.note(note)) }
                // A conversation's widget runs with the permissions it would have
                // once saved: none, or the network for the hosts it declares.
                switch AINetworkDeclaration.parse(json: reply.declaration) {
                case .none:
                    manifest = request.sandbox.map { $0.manifest(declaring: []) }
                        ?? AINetworkDeclaration.manifest(name: "AI Preview", domains: [])
                    await onEvent(.declared([]))
                case .declared(let declaration):
                    manifest = request.sandbox.map { $0.manifest(declaring: declaration.domains) }
                        ?? declaration.manifest(name: "AI Preview")
                    await onEvent(.declared(declaration.domains))
                case .invalid(let reason):
                    declarationError = "The network declaration block is not valid: \(reason)."
                }
            } else {
                jsx = PromptBuilder.stripCodeFences(chatResult.content)
            }
            let hasCode = !jsx.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            // A reply without code leaves the code to change as it was.
            if hasCode || latestCode == nil { latestCode = jsx }
            await onEvent(.produced(iteration: iteration, jsx: jsx))

            // None of these is run: the model is told what is wrong and asked again.
            let notRunnable: String?
            if !hasCode {
                notRunnable = "The reply contained no JSX code."
            } else if chatResult.truncated {
                notRunnable = "The reply was cut off at the output limit. Return a shorter, complete widget."
            } else {
                notRunnable = declarationError
            }
            if let notRunnable {
                lastError = notRunnable
                lastLogs = []
                await onEvent(.ranFailed(iteration: iteration, errorSummary: notRunnable, logs: []))
                continue
            }

            await onEvent(.running(iteration: iteration))
            let runResult = await bridge.run(jsx: jsx, in: package, size: request.size, manifest: manifest)

            if Task.isCancelled {
                return .cancelled(usage: cumulativeUsage)
            }

            // An attribute that does not exist is ignored when the widget runs,
            // so running proves nothing about it.
            let unknown = AIJSXCheck.summary(of: jsx)

            if runResult.didSucceed, let element = runResult.element {
                // Not on the last attempt: a widget that runs is better than none.
                if let unknown, iteration < iterationLimit {
                    lastError = unknown
                    lastLogs = runResult.logs
                    await onEvent(.ranFailed(iteration: iteration, errorSummary: unknown, logs: runResult.logs))
                    continue
                }
                await onEvent(.ranSucceeded(iteration: iteration))
                return .succeeded(jsx: jsx, element: element, usage: cumulativeUsage)
            }

            var summary: String
            if let err = runResult.error {
                summary = err.summaryForPrompt
            } else if runResult.element == nil {
                summary = "Runtime returned no element."
            } else {
                summary = "Runtime returned a fallback/placeholder element. The widget did not render real content."
            }
            if let unknown { summary += "\n\n" + unknown }
            lastError = summary
            lastLogs = runResult.logs
            await onEvent(.ranFailed(iteration: iteration, errorSummary: summary, logs: runResult.logs))
        }

        return .exhausted(lastJSX: latestCode, lastError: lastError, usage: cumulativeUsage)
    }
}
