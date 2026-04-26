import Foundation

@MainActor
final class OnboardingViewModel: ObservableObject {
    @Published var currentIndex = 0

    let steps = OnboardingStep.all
    private let storage: UserDefaultsService

    init(storage: UserDefaultsService = .shared) {
        self.storage = storage
    }

    var isLastStep: Bool {
        currentIndex == steps.count - 1
    }

    func advance() -> Bool {
        if isLastStep {
            storage.hasSeenOnboarding = true
            return true
        }

        currentIndex += 1
        return false
    }
}
