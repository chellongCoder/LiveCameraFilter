import CoreImage
import Metal

final class FilterEngine {
    private let context: CIContext
    private let filterNames = [
        "CISepiaTone",
        "CIPhotoEffectChrome",
        "CIPhotoEffectFade",
        "CIPhotoEffectInstant",
        "CIPhotoEffectMono",
        "CIPhotoEffectNoir",
        "CIPhotoEffectProcess",
        "CIPhotoEffectTonal",
        "CIPhotoEffectTransfer",
        "CIVignette"
    ]

    init() {
        if let device = MTLCreateSystemDefaultDevice() {
            context = CIContext(mtlDevice: device)
        } else {
            context = CIContext(options: nil)
        }
    }

    func randomFilterName() -> String {
        filterNames.randomElement() ?? "CIPhotoEffectChrome"
    }
}
