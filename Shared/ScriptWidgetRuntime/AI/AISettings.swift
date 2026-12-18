//
//  AISettings.swift
//  ScriptWidget
//
//  Persistent configuration for the AI Generate feature.
//
//  Storage model
//  -------------
//  - AIProfile: one provider/model entry. Non-secret fields persist as
//    JSON in the app-group UserDefaults under `ai.profiles.v2`. The
//    apiKey field is held separately in the Keychain (account
//    `scriptwidget.profile.apiKey.<id>`) and never written to
//    UserDefaults.
//  - Active profile id under `ai.activeProfileID`.
//  - Agent-loop globals (maxIterations / temperature) are app-wide.
//
//  Auth methods per profile:
//    .apiKey  → settings.apiKey holds the literal key.
//    .oauth   → AIOpenAIOAuthVault holds the credential, keyed by the
//               account ID embedded in the access token. settings.apiKey
//               stores the (raw) access token at last sign-in so the
//               vault can find the matching record.
//

import Foundation

enum AIAuthMethod: String, Codable {
    case none
    case apiKey
    case oauth
}

enum AIProviderKind: String, Codable {
    case applePrivateCloudCompute
    case openAICompatible
    case ollama
    /// The Anthropic Messages API (`/v1/messages`, `x-api-key`).
    case anthropic
}

struct AIProfile: Identifiable, Equatable {
    var id: String
    var name: String
    var baseURL: String
    var model: String
    /// Lives in Keychain, hydrated by `AISettingsStore` after JSON decode
    /// and stripped before encode. Never persisted to UserDefaults.
    var apiKey: String
    var authMethod: AIAuthMethod
    var providerKind: AIProviderKind = .openAICompatible

    static let defaultBaseURL = "https://api.openai.com"
    static let defaultModel = "gpt-4o-mini"

    static func makeDefault(named name: String = "Default") -> AIProfile {
        AIProfile(
            id: UUID().uuidString,
            name: name,
            baseURL: defaultBaseURL,
            model: defaultModel,
            apiKey: "",
            authMethod: .apiKey
        )
    }

    static func makeApplePrivateCloudCompute(named name: String = "Apple Intelligence") -> AIProfile {
        AIProfile(
            id: UUID().uuidString,
            name: name,
            baseURL: "",
            model: "Private Cloud Compute",
            apiKey: "",
            authMethod: .apiKey,
            providerKind: .applePrivateCloudCompute
        )
    }

    static let anthropicBaseURL = "https://api.anthropic.com"
    static let anthropicDefaultModel = "claude-fable-5-2"
    /// The same list as Android's `AiProviderKind.ANTHROPIC`.
    static let anthropicSuggestedModels = ["claude-fable-5-2", "claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"]

    static func makeAnthropic() -> AIProfile {
        AIProfile(id: UUID().uuidString, name: "Anthropic", baseURL: anthropicBaseURL, model: anthropicDefaultModel,
                  apiKey: "", authMethod: .apiKey, providerKind: .anthropic)
    }

    static func makeOllama() -> AIProfile {
        AIProfile(id: UUID().uuidString, name: "Ollama", baseURL: "http://localhost:11434", model: "",
                  apiKey: "", authMethod: .none, providerKind: .ollama)
    }

    var imageEndpoint: URL? {
        guard providerKind == .openAICompatible || providerKind == .anthropic,
              let url = endpointURL, url.scheme?.lowercased() == "https" else { return nil }
        return url
    }

    var endpointURL: URL? {
        guard let components = URLComponents(string: normalizedBaseURL),
              ["https", "http"].contains(components.scheme?.lowercased() ?? ""),
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil,
              !components.path.hasSuffix("/chat/completions"),
              !components.path.hasSuffix("/messages") else { return nil }
        return components.url
    }

    var isConfigured: Bool {
        if providerKind == .applePrivateCloudCompute { return true }
        guard endpointURL != nil, !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        // The Messages API always takes a key.
        if providerKind == .anthropic { return !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if authMethod == .none { return true }
        if authMethod == .oauth && !isOpenAIHost { return false }
        return !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Credentials belong to an endpoint, not a reusable provider preset.
    func changingEndpoint(to address: String) -> AIProfile {
        var result = self
        result.baseURL = address
        if result.normalizedBaseURL != normalizedBaseURL {
            result.apiKey = ""
            result.authMethod = providerKind == .ollama ? .none : .apiKey
        }
        return result
    }

    var normalizedBaseURL: String {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            switch providerKind {
            case .ollama: return "http://localhost:11434"
            case .anthropic: return AIProfile.anthropicBaseURL
            default: return AIProfile.defaultBaseURL
            }
        }
        // SwiftOpenAI appends /v1 itself.
        var normalized = trimmed
        while normalized.hasSuffix("/") {
            normalized.removeLast()
        }
        if normalized.hasSuffix("/v1") {
            normalized.removeLast(3)
        }
        while normalized.hasSuffix("/") {
            normalized.removeLast()
        }
        return normalized
    }

    var isOpenAIHost: Bool {
        normalizedBaseURL == AIProfile.defaultBaseURL
    }
}

extension AIProfile: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, name, baseURL, model, authMethod, providerKind
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        baseURL = try c.decode(String.self, forKey: .baseURL)
        model = try c.decode(String.self, forKey: .model)
        authMethod = try c.decode(AIAuthMethod.self, forKey: .authMethod)
        providerKind = try c.decodeIfPresent(AIProviderKind.self, forKey: .providerKind) ?? .openAICompatible
        apiKey = ""  // hydrated from Keychain by AISettingsStore
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(baseURL, forKey: .baseURL)
        try c.encode(model, forKey: .model)
        try c.encode(authMethod, forKey: .authMethod)
        try c.encode(providerKind, forKey: .providerKind)
        // apiKey is intentionally omitted — Keychain owns it.
    }
}

enum AISettingsKey {
    static let profiles         = "ai.profiles.v2"
    static let activeProfileID  = "ai.activeProfileID"
    static let maxIterations    = "ai.maxIterations"
    static let temperature      = "ai.temperature"
}

/// Snapshot consumed by AIClient / AgentLoop. Bakes the active profile
/// together with the agent-loop globals.
struct AISettings: Equatable {
    var profile: AIProfile
    var maxIterations: Int
    var temperature: Double

    static let defaultBaseURL = AIProfile.defaultBaseURL
    static let defaultModel = AIProfile.defaultModel
    static let defaultMaxIterations = 20
    static let defaultTemperature = 0.7

    static let `default` = AISettings(
        profile: AIProfile.makeDefault(),
        maxIterations: defaultMaxIterations,
        temperature: defaultTemperature
    )

    var isConfigured: Bool { profile.isConfigured }
    var normalizedBaseURL: String { profile.normalizedBaseURL }

    // Convenience pass-throughs (call sites still read these).
    var apiKey: String { profile.apiKey }
    var baseURL: String { profile.baseURL }
    var model: String { profile.model }
    var authMethod: AIAuthMethod { profile.authMethod }
    var providerKind: AIProviderKind { profile.providerKind }
}

final class AISettingsStore {
    static let shared = AISettingsStore()

    static let changedNotification = Notification.Name("AISettingsStoreChanged")

    private static let apiKeyAccountPrefix = "scriptwidget.profile.apiKey"
    private static let applePCCMigration = "ai.applePrivateCloudComputeMigration.v1"

    private let defaults: UserDefaults
    private let keychain = AIKeychain.live

    init(defaults: UserDefaults = UserDefaults(suiteName: "group.everettjf.scriptwidget") ?? .standard) {
        self.defaults = defaults
    }

    // MARK: - Profiles

    func loadProfiles() -> [AIProfile] {
        if let data = defaults.data(forKey: AISettingsKey.profiles),
           let decoded = try? JSONDecoder().decode([AIProfile].self, from: data),
           !decoded.isEmpty {
            var profiles = decoded.map { hydrateAPIKey($0) }
            if !profiles.contains(where: { $0.providerKind == .applePrivateCloudCompute }) {
                let appleProfile = AIProfile.makeApplePrivateCloudCompute()
                profiles.insert(appleProfile, at: 0)
                let shouldActivate = defaults.string(forKey: AISettingsKey.activeProfileID) == nil
                saveProfiles(
                    profiles,
                    activeID: shouldActivate ? appleProfile.id : nil,
                    notify: false
                )
                defaults.set(true, forKey: Self.applePCCMigration)
            }
            return profiles
        }
        // First launch: Apple PCC is zero-configuration. Users can add an
        // OpenAI-compatible profile as an explicit fallback.
        let fresh = [AIProfile.makeApplePrivateCloudCompute()]
        saveProfiles(fresh, activeID: fresh[0].id, notify: false)
        defaults.set(true, forKey: Self.applePCCMigration)
        return fresh
    }

    func loadActiveProfileID() -> String {
        if let stored = defaults.string(forKey: AISettingsKey.activeProfileID),
           !stored.isEmpty {
            return stored
        }
        let profiles = loadProfiles()
        let id = profiles.first?.id ?? ""
        defaults.set(id, forKey: AISettingsKey.activeProfileID)
        return id
    }

    func loadActiveProfile() -> AIProfile {
        let profiles = loadProfiles()
        let activeID = loadActiveProfileID()
        return profiles.first(where: { $0.id == activeID }) ?? profiles.first ?? AIProfile.makeDefault()
    }

    func saveProfiles(_ profiles: [AIProfile], activeID: String? = nil, notify: Bool = true) {
        // Persist secrets to Keychain first so a crash between the two
        // writes leaves us with extra Keychain entries (harmless) rather
        // than a JSON that references missing keys.
        for profile in profiles {
            persistAPIKey(profile)
        }
        let data = try? JSONEncoder().encode(profiles)
        defaults.set(data, forKey: AISettingsKey.profiles)
        if let activeID {
            defaults.set(activeID, forKey: AISettingsKey.activeProfileID)
        } else if let current = defaults.string(forKey: AISettingsKey.activeProfileID),
                  !profiles.contains(where: { $0.id == current }) {
            defaults.set(profiles.first?.id ?? "", forKey: AISettingsKey.activeProfileID)
        }
        if notify {
            NotificationCenter.default.post(name: AISettingsStore.changedNotification, object: nil)
        }
    }

    func setActiveProfile(id: String) {
        defaults.set(id, forKey: AISettingsKey.activeProfileID)
        NotificationCenter.default.post(name: AISettingsStore.changedNotification, object: nil)
    }

    func upsertProfile(_ profile: AIProfile) {
        var profiles = loadProfiles()
        if let idx = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[idx] = profile
        } else {
            profiles.append(profile)
        }
        saveProfiles(profiles)
    }

    func deleteProfile(id: String) {
        keychain.removeValue(for: apiKeyAccount(for: id))
        var profiles = loadProfiles()
        profiles.removeAll(where: { $0.id == id })
        if profiles.isEmpty {
            profiles = [AIProfile.makeDefault()]
        }
        let active = loadActiveProfileID()
        let newActive = profiles.contains(where: { $0.id == active }) ? active : profiles[0].id
        saveProfiles(profiles, activeID: newActive)
    }

    // MARK: - Agent-loop globals

    func loadMaxIterations() -> Int {
        defaults.object(forKey: AISettingsKey.maxIterations) as? Int ?? AISettings.defaultMaxIterations
    }

    func loadTemperature() -> Double {
        defaults.object(forKey: AISettingsKey.temperature) as? Double ?? AISettings.defaultTemperature
    }

    func saveAgentLoop(maxIterations: Int, temperature: Double) {
        defaults.set(maxIterations, forKey: AISettingsKey.maxIterations)
        defaults.set(temperature, forKey: AISettingsKey.temperature)
        NotificationCenter.default.post(name: AISettingsStore.changedNotification, object: nil)
    }

    // MARK: - Combined snapshot for AIClient / AgentLoop

    func load() -> AISettings {
        AISettings(
            profile: loadActiveProfile(),
            maxIterations: loadMaxIterations(),
            temperature: loadTemperature()
        )
    }

    // MARK: - Keychain plumbing

    private func apiKeyAccount(for id: String) -> String {
        "\(Self.apiKeyAccountPrefix).\(id)"
    }

    private func hydrateAPIKey(_ profile: AIProfile) -> AIProfile {
        var hydrated = profile
        hydrated.apiKey = keychain.value(for: apiKeyAccount(for: profile.id)) ?? ""
        return hydrated
    }

    private func persistAPIKey(_ profile: AIProfile) {
        if profile.providerKind == .applePrivateCloudCompute {
            keychain.removeValue(for: apiKeyAccount(for: profile.id))
            return
        }
        let trimmed = profile.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            keychain.removeValue(for: apiKeyAccount(for: profile.id))
        } else {
            keychain.set(trimmed, for: apiKeyAccount(for: profile.id))
        }
    }
}
