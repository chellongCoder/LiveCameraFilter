import GoogleMobileAds
import SwiftUI

@MainActor
final class InterstitialAdManager: NSObject, ObservableObject {
    @Published private(set) var isReady = false

    private let visibilityPolicy: AdsVisibilityPolicy
    private var interstitialAd: InterstitialAd?
    private var presentationContinuation: CheckedContinuation<Void, Never>?

    init(storage: UserDefaultsService = .shared) {
        self.visibilityPolicy = AdsVisibilityPolicy(storage: storage)
    }

    func loadIfNeeded() async {
        guard visibilityPolicy.shouldShowAds else {
            clearAd()
            return
        }

        guard interstitialAd == nil else { return }

        do {
            let ad = try await InterstitialAd.load(
                with: AdMobConfig.splashInterstitialAdUnitID,
                request: Request()
            )
            ad.fullScreenContentDelegate = self
            interstitialAd = ad
            isReady = true
        } catch {
            clearAd()
            print("Failed to load splash interstitial ad: \(error.localizedDescription)")
        }
    }

    func presentIfAvailable() async {
        guard visibilityPolicy.shouldShowAds else {
            clearAd()
            return
        }

        guard let interstitialAd,
              let rootViewController = AdMobViewControllerProvider.currentRootViewController()
        else { return }

        await withCheckedContinuation { continuation in
            presentationContinuation = continuation
            interstitialAd.present(from: rootViewController)
        }
    }

    private func clearAd() {
        interstitialAd = nil
        isReady = false
    }

    private func finishPresentation() {
        clearAd()
        presentationContinuation?.resume()
        presentationContinuation = nil
    }
}

extension InterstitialAdManager: FullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        finishPresentation()
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        print("Failed to present splash interstitial ad: \(error.localizedDescription)")
        finishPresentation()
    }
}
