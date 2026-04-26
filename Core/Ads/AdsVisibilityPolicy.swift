struct AdsVisibilityPolicy {
    private let storage: UserDefaultsService

    init(storage: UserDefaultsService = .shared) {
        self.storage = storage
    }

    var shouldShowAds: Bool {
        !storage.isPremium
    }
}
