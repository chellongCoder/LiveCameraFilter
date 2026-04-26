import GoogleMobileAds
import UIKit

enum AdMobConfig {
    static let appID = "ca-app-pub-3940256099942544~1458002511"
    static let splashInterstitialAdUnitID = "ca-app-pub-3940256099942544/4411468910"
    static let nativeAdUnitID = "ca-app-pub-3940256099942544/3986624511"
}

@MainActor
enum AdMobViewControllerProvider {
    static func currentRootViewController() -> UIViewController? {
        let foregroundScene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }

        return foregroundScene?
            .windows
            .first { $0.isKeyWindow }?
            .rootViewController?
            .topMostPresentedViewController
    }
}

private extension UIViewController {
    var topMostPresentedViewController: UIViewController {
        if let presentedViewController {
            return presentedViewController.topMostPresentedViewController
        }

        if let navigationController = self as? UINavigationController,
           let visibleViewController = navigationController.visibleViewController {
            return visibleViewController.topMostPresentedViewController
        }

        if let tabBarController = self as? UITabBarController,
           let selectedViewController = tabBarController.selectedViewController {
            return selectedViewController.topMostPresentedViewController
        }

        return self
    }
}
