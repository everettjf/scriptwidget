import Combine
import StoreKit

@MainActor
final class AIStorefront: ObservableObject {
    static let shared = AIStorefront()

    @Published private(set) var allowsAI = false
    private let lookup: Task<Bool, Never>

    init(countryCode: @escaping @Sendable () async -> String? = { await Storefront.current?.countryCode }) {
        // Use the current storefront once per launch. An absent storefront is
        // also possible outside the App Store, so only CHN disables AI.
        lookup = Task { await countryCode() != "CHN" }
        Task { [weak self] in _ = await self?.resolve() }
    }

    func resolve() async -> Bool {
        let allowed = await lookup.value
        if allowsAI != allowed { allowsAI = allowed }
        return allowed
    }
}
