import GoogleMobileAds
import SwiftUI

@MainActor
final class NativeAdLoader: NSObject, ObservableObject {
    @Published private(set) var nativeAd: NativeAd?
    @Published private(set) var isLoading = false

    private let visibilityPolicy: AdsVisibilityPolicy
    private var adLoader: AdLoader?

    init(storage: UserDefaultsService = .shared) {
        self.visibilityPolicy = AdsVisibilityPolicy(storage: storage)
    }

    var shouldShowAds: Bool {
        visibilityPolicy.shouldShowAds
    }

    func loadIfNeeded() {
        guard visibilityPolicy.shouldShowAds else {
            nativeAd = nil
            adLoader = nil
            isLoading = false
            return
        }

        guard nativeAd == nil, !isLoading else { return }

        isLoading = true

        let adLoader = AdLoader(
            adUnitID: AdMobConfig.nativeAdUnitID,
            rootViewController: AdMobViewControllerProvider.currentRootViewController(),
            adTypes: [.native],
            options: nil
        )
        adLoader.delegate = self
        self.adLoader = adLoader
        adLoader.load(Request())
    }
}

extension NativeAdLoader: AdLoaderDelegate, NativeAdLoaderDelegate {
    func adLoader(_ adLoader: AdLoader, didReceive nativeAd: NativeAd) {
        isLoading = false

        guard visibilityPolicy.shouldShowAds else {
            self.nativeAd = nil
            return
        }

        nativeAd.rootViewController = AdMobViewControllerProvider.currentRootViewController()
        self.nativeAd = nativeAd
    }

    func adLoader(_ adLoader: AdLoader, didFailToReceiveAdWithError error: Error) {
        isLoading = false
        nativeAd = nil
        print("Failed to load native ad: \(error.localizedDescription)")
    }
}
