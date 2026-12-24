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
    /// Active introductory trial, including restored and deferred purchases.
    private(set) var lastTrialEnd: Date?
    private(set) var trialEligible = false
    private(set) var trialDuration: String?
    private(set) var trialHasReminderWindow = false
    /// Installed by AppModel so every entitlement path persists and schedules the trial.
    var onTrialChanged: ((Date?) async -> Void)?
    private(set) var isLoading = false
    /// What to say under the button: why there is no price, or how a purchase ended.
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

    /// A copy put on a phone by hand, with no App Store behind it (`TEST_COPY`, set only by that build): it
    /// shows the planned prices, so the pages about Plus can be judged as buyers will see them.
    static let isTestCopy: Bool = {
        #if TEST_COPY
        return true
        #else
        return false
        #endif
    }()
    static var showsDemoPrices: Bool { ScreenshotMode.screen != nil || isTestCopy }

    var yearly: Product? { products.first { $0.id == Self.yearlyID } }
    var monthly: Product? { products.first { $0.id == Self.monthlyID } }

    var offersTrial: Bool { Self.showsDemoPrices || (trialEligible && trialDuration != nil) }
    /// A week: the day the khatmah ends can be told only after three days of reading, and three days was the
    /// whole trial (24 Dec 2026). The App Store's own offer decides once it is loaded.
    var trialLength: String { trialDuration ?? Copy.Common.days(7) }
    private(set) var trialDays = 7
    var showsTrialReminder: Bool { ScreenshotMode.screen != nil || trialHasReminderWindow }

    func load(force: Bool = false) async {
        guard !isLoading else { return }
        lastError = nil
        if !force && products.count == Self.productIDs.count { await loadTrialEligibility(); return }
        isLoading = true
        defer { isLoading = false }
        do {
            products = try await Product.products(for: Self.productIDs)
            if products.count != Self.productIDs.count { lastError = Copy.Paywall.storeUnavailable }
            await loadTrialEligibility()
        } catch {
            lastError = Copy.Paywall.storeUnavailable
        }
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var active = false
        var trialEnd: Date?
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, Self.productIDs.contains(t.productID), t.revocationDate == nil {
                active = true
                if t.offerType == .introductory, let ends = t.expirationDate, ends > .now {
                    trialEnd = max(trialEnd ?? .distantPast, ends)
                }
            }
        }
        hasPlus = active
        lastTrialEnd = trialEnd
        await onTrialChanged?(trialEnd)
    }

    /// Returns true when the purchase went through. Otherwise `lastError` says why, unless it was called off.
    func purchase(_ product: Product) async -> Bool {
        lastError = nil
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                // Paid for, perhaps, so not «try again»: restoring asks the App Store once more.
                guard case .verified(let t) = verification else { lastError = Copy.Paywall.unverified; return false }
                await t.finish()
                await refreshEntitlements()
                let isTrial = t.offerType == .introductory
                Analytics.track(isTrial ? .trialStarted : .purchase, ["product": product.id])
                return true
            case .pending:
                // A parent's approval, or the bank's. The button just came back, as if nothing had been pressed.
                lastError = Copy.Paywall.waitingApproval
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            lastError = Self.words(for: error)
            return false
        }
    }

    /// Returns true when there is a subscription to go on with. Otherwise `lastError` says so, unless it was
    /// called off at the password.
    func restore() async -> Bool {
        lastError = nil
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            await loadTrialEligibility()
            if !hasPlus { lastError = Copy.Paywall.nothingToRestore }
            return hasPlus
        } catch {
            lastError = Self.words(for: error)
            return false
        }
    }

    /// Our words: the system's are for developers («Unable to Complete Request»). None when it was called off.
    private static func words(for error: Error) -> String? {
        if let error = error as? StoreKitError {
            switch error {
            case .userCancelled: return nil
            case .networkError: return Copy.Paywall.storeUnavailable
            default: return Copy.Paywall.purchaseFailed
            }
        }
        if let error = error as? Product.PurchaseError, case .purchaseNotAllowed = error { return Copy.Paywall.notAllowed }
        return Copy.Paywall.purchaseFailed
    }

    private func loadTrialEligibility() async {
        trialEligible = await trialAvailable()
        guard let offer = yearly?.subscription?.introductoryOffer, offer.paymentMode == .freeTrial else {
            trialDuration = nil
            trialHasReminderWindow = false
            return
        }
        let value = offer.period.value * offer.periodCount
        trialHasReminderWindow = offer.period.unit != .day || value > 2
        switch offer.period.unit {
        case .day: trialDuration = Copy.Common.days(value); trialDays = value
        // One week is said in days, as its steps are.
        case .week: trialDuration = value == 1 ? Copy.Common.days(7) : Copy.Paywall.trialWeeks(value); trialDays = value * 7
        case .month: trialDuration = Copy.Paywall.trialMonths(value); trialDays = value * 30
        case .year: trialDuration = Copy.Paywall.trialYears(value); trialDays = value * 365
        @unknown default: trialDuration = nil
        }
    }

    /// Whether this person can still get the free trial on the yearly plan.
    func trialAvailable() async -> Bool {
        guard let sub = yearly?.subscription, sub.introductoryOffer?.paymentMode == .freeTrial else { return false }
        return await sub.isEligibleForIntroOffer
    }
}
