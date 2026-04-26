import Foundation

@MainActor
final class SplashViewModel: ObservableObject {
    @Published private(set) var heroUserImage: String
    @Published private(set) var accessories: [SplashSticker]

    let loadingDuration: TimeInterval = 10.5

    private let storage: UserDefaultsService

    init(storage: UserDefaultsService = .shared) {
        self.storage = storage
        self.heroUserImage = SplashStickerCatalog.randomHeroUser()
        self.accessories = SplashStickerCatalog.accessories
    }

    func start() async -> AppRoute? {
        do {
            try await Task.sleep(for: .seconds(loadingDuration))
        } catch {
            return nil
        }

        return nextRoute
    }

    private var nextRoute: AppRoute {
        storage.hasSeenOnboarding ? .paywall : .onboarding
    }
}
