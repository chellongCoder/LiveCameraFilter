import Foundation

final class UserDefaultsService {
    static let shared = UserDefaultsService()

    private enum Key {
        static let hasSeenOnboarding = "hasSeenOnboarding"
        static let isPremium = "isPremium"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var hasSeenOnboarding: Bool {
        get { defaults.bool(forKey: Key.hasSeenOnboarding) }
        set { defaults.set(newValue, forKey: Key.hasSeenOnboarding) }
    }

    var isPremium: Bool {
        get { defaults.bool(forKey: Key.isPremium) }
        set { defaults.set(newValue, forKey: Key.isPremium) }
    }
}
