import CoreGraphics
import Foundation
import SwiftUI

struct SplashSticker: Identifiable {
    let id = UUID()
    let imageName: String
    let offset: CGSize
    let rotation: Angle
    let size: CGFloat
}

enum SplashStickerCatalog {
    static let heroUsers = ["user1", "user2"]

    static func randomHeroUser() -> String {
        heroUsers.randomElement() ?? "user1"
    }

    static let accessories: [SplashSticker] = [
        SplashSticker(
            imageName: "sticker_jacket",
            offset: CGSize(width: -120, height: -110),
            rotation: .degrees(-14),
            size: 120
        ),
        SplashSticker(
            imageName: "sticker_camera",
            offset: CGSize(width: 130, height: -20),
            rotation: .degrees(16),
            size: 96
        ),
        SplashSticker(
            imageName: "sticker_car",
            offset: CGSize(width: -130, height: 70),
            rotation: .degrees(-10),
            size: 110
        ),
        SplashSticker(
            imageName: "sticker_shoes",
            offset: CGSize(width: 120, height: 130),
            rotation: .degrees(12),
            size: 110
        )
    ]
}
