import GoogleMobileAds
import SwiftUI

@main
struct FilterCameraApp: App {
    @StateObject private var coordinator = AppCoordinator()

    init() {
        MobileAds.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootRouteView()
                .environmentObject(coordinator)
        }
    }
}

private struct RootRouteView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        switch coordinator.route {
        case .splash:
            SplashView()
        case .onboarding:
            OnboardingView()
        case .paywall:
            PaywallView()
        case .camera:
            CameraView()
        case .result(let videoURL):
            ResultView(videoURL: videoURL)
        }
    }
}
