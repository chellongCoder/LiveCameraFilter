import Foundation

@MainActor
final class AppCoordinator: ObservableObject {
    @Published private(set) var route: AppRoute = .splash

    func go(_ route: AppRoute) {
        self.route = route
    }
}
