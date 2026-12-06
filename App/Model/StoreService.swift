import Foundation
import Observation
import StoreKit

/// StoreKit 2 subscriptions. Prices come from App Store Connect (or Products.storekit when run
/// from Xcode). RevenueCat can wrap this later for price tests without changing the paywall.
@MainActor
@Observable
final class StoreService {
    static let yearlyID = "app.khatmatalbait.plus.yearly"
    static let monthlyID = "app.khatmatalbait.plus.monthly"
    static let productIDs = [yearlyID, monthlyID]

    private(set) var products: [Product] = []
    private(set) var hasPlus = false
    /// End of a trial started in this session (the paywall saves it so we can remind the day before).
    private(set) var lastTrialEnd: Date?
    private(set) var isLoading = false
    var lastError: String? = nil

    @ObservationIgnored private var updates: Task<Void, Never>? = nil

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshEntitlements()
            }
        }
    }

    var yearly: Product? { products.first { $0.id == Self.yearlyID } }
    var monthly: Product? { products.first { $0.id == Self.monthlyID } }

    func load() async {
        guard products.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            products = try await Product.products(for: Self.productIDs)
        } catch {
            lastError = error.localizedDescription
        }
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, Self.productIDs.contains(t.productID), t.revocationDate == nil {
                active = true
            }
        }
        hasPlus = active
    }

    /// Returns true when the purchase went through.
    func purchase(_ product: Product) async -> Bool {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let t) = verification else { return false }
                await t.finish()
                await refreshEntitlements()
                let isTrial = t.offerType == .introductory
                Analytics.track(isTrial ? .trialStarted : .purchase, ["product": product.id])
                if isTrial { lastTrialEnd = t.expirationDate }
                return true
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshEntitlements()
    }

    /// Whether this person can still get the free trial on the yearly plan.
    func trialAvailable() async -> Bool {
        guard let sub = yearly?.subscription, sub.introductoryOffer != nil else { return false }
        return await sub.isEligibleForIntroOffer
    }
}
