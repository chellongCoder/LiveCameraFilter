import CoreImage

/// Protocol cho mọi sticker/AR filter trong app.
protocol StickerFilter: AnyObject {
    /// Composite sticker lên camera frame.
    /// - Parameters:
    ///   - camera: CIImage gốc từ camera (đã rotate về portrait).
    ///   - time: Giây kể từ lần `reset()` gần nhất — dùng cho physics deltaTime.
    ///   - frameSize: Kích thước frame (pixels, portrait).
    func compose(camera: CIImage, time: TimeInterval, frameSize: CGSize) -> CIImage

    /// Reset toàn bộ game state (gọi khi bắt đầu record mới).
    func reset()
}
