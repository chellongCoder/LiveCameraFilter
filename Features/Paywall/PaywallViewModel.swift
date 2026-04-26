import Foundation

@MainActor
final class PaywallViewModel: ObservableObject {
    @Published var selectedPlan: SubscriptionPlan = SubscriptionPlan.mockPlans[1]
    @Published var canClose = false

    let plans = SubscriptionPlan.mockPlans
    private let storage: UserDefaultsService

    init(storage: UserDefaultsService = .shared) {
        self.storage = storage
    }

    func select(_ plan: SubscriptionPlan) {
        selectedPlan = plan
    }

    func continueAsPremium() {
        storage.isPremium = true
    }

    func revealCloseButton() async {
        try? await Task.sleep(for: .seconds(5))
        canClose = true
    }
}
