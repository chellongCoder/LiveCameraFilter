import CoreImage
import os
import UIKit

// MARK: - WeddingRingsFilter

/// AR mini-game filter:
/// - 2 nhẫn vàng lớn cố định ở 2 bên (trái/phải, half-visible).
/// - 1 nhẫn nhỏ rơi từ trên, bounce trái-phải theo vật lý đàn hồi.
/// - Mỗi lần bounce → hitCount++, text "I have X years to get married!" cập nhật.
/// - Khi nhẫn rơi khỏi vùng bounce → `onGameOver` được gọi.
final class WeddingRingsFilter: StickerFilter {

    // MARK: - Callbacks

    /// Được gọi 1 lần khi nhẫn rơi xuống dưới vùng bounce (game over).
    /// Luôn dispatch lên main queue.
    var onGameOver: (() -> Void)?

    // MARK: - Assets (cached, load 1 lần)

    private let bigRingCI:  CIImage?   // filter_ring_big  — khung vàng lớn
    private let smallRingCI: CIImage?  // filter_ring_pair — nhẫn cặp nhỏ (bouncing)

    // MARK: - Physics constants (screen-normalized, y↓ increases downward)

    /// Tăng tốc trọng lực (normalized/s²).
    private let gravity:      CGFloat = 0.48
    /// Hệ số giữ năng lượng ngang mỗi lần bounce (< 1 = mất dần).
    private let restitution:  CGFloat = 0.83
    /// Vận tốc kick lên (nhân với |velX|) — giảm tự nhiên cùng velX.
    private let kickFactor:   CGFloat = 0.95
    /// Vận tốc ngang ban đầu.
    private let initVelX:     CGFloat = 0.30

    // MARK: - Layout (screen-normalized, y↓)

    /// Inner edge của nhẫn trái = điểm bounce trái.
    // x ∈ [0..1] biểu diễn vị trí trong CORRIDOR giữa 2 nhẫn lớn
    // 0 = chạm nhẫn trái, 1 = chạm nhẫn phải
    private let leftWall:  CGFloat = 0.0
    private let rightWall: CGFloat = 1.0
    /// Giới hạn dưới: nếu nhẫn nhỏ vượt qua đây → game over.
    private let bottomBoundary: CGFloat = 0.90
    /// Vị trí tâm Y (screen-norm) của 2 nhẫn lớn.
    private let bigRingCenterYNorm: CGFloat = 0.58
    /// Kích thước nhẫn lớn (ratio so với frame width) — lớn, half-visible hai bên.
    private let bigRingSizeRatio: CGFloat = 0.70
    /// Kích thước nhẫn nhỏ (ratio so với frame width).
    private let smallSizeRatio:  CGFloat = 0.18

    // MARK: - Physics state (mutable, protected by OSAllocatedUnfairLock)

    private struct PhysicsState {
        var x: CGFloat  = 0.5   // corridor position [0..1], 0=trái, 1=phải
        var y: CGFloat  = 0.05  // screen-norm [0..1], 0=top
        var vx: CGFloat = 0     // velocity X (corridor units/s), positive=phải
        var vy: CGFloat = 0     // velocity Y (screen-norm/s), positive=xuống
        var hitCount: Int    = 0
        var isGameOver: Bool = false
        var lastTime: TimeInterval = 0
        var isStarted: Bool = false
    }
    private let lock = OSAllocatedUnfairLock(initialState: PhysicsState())

    // MARK: - Text cache

    private struct TextCache {
        var hitCount: Int = -1
        var image: CIImage? = nil
    }
    private var textCache = TextCache()

    // MARK: - Pending reset (set from main, consumed on video queue)

    private let pendingReset = OSAllocatedUnfairLock(initialState: false)

    // MARK: - Init

    init() {
        bigRingCI  = Self.loadCI("filter_ring_big")
        smallRingCI = Self.loadCI("filter_ring_pair")
    }

    // MARK: - StickerFilter

    func reset() {
        pendingReset.withLock { $0 = true }
    }

    func compose(camera: CIImage, time: TimeInterval, frameSize: CGSize) -> CIImage {
        // Consume pending reset
        if pendingReset.withLock({ old in let v = old; old = false; return v }) {
            lock.withLock { $0 = PhysicsState() }
            textCache = TextCache()
        }

        // Advance physics
        let state = lock.withLock { s -> PhysicsState in
            advancePhysics(&s, time: time)
            return s
        }

        let w = frameSize.width
        let h = frameSize.height

        // ── Convert screen-norm → CIImage coords ──────────────────────────
        // CIImage origin = bottom-left, y↑. Screen origin = top-left, y↓.
        // screenNorm_y → CI_y = h * (1 - screenNorm_y)
        // w = portrait width (~720), h = portrait height (~1280)

        let bigSize  = bigRingSizeRatio * w           // ~504px
        let bigCIY   = h * (1.0 - bigRingCenterYNorm) // ~538px from bottom

        // Big rings: chỉ half visible (center kéo ra ngoài biên trái/phải)
        let bigHalfSize = bigSize * 0.5
        let leftRingCIX  = bigHalfSize * 0.30        // left ring center 30% của bán kính vào trong
        let rightRingCIX = w - bigHalfSize * 0.30    // right ring center đối xứng

        // Bounce walls = inner edge của 2 nhẫn lớn (tính trong pixel)
        let leftWallPx  = leftRingCIX  + bigHalfSize * 0.55
        let rightWallPx = rightRingCIX - bigHalfSize * 0.55

        let smallSize = smallSizeRatio * w
        // Convert physics (screen-norm [0..1], y↓) → CIImage pixel coords
        // Map x: [0..1] → [leftWallPx .. rightWallPx]
        let smallCIX = leftWallPx + (rightWallPx - leftWallPx) * state.x
        let smallCIY = h * (1.0 - state.y)

        // Pulse on impact: tăng scale khi gần tường
        let distL = state.x          // 0 = at left wall
        let distR = 1.0 - state.x   // 0 = at right wall
        let minDist = min(distL, distR)
        let pulse = 1.0 + 0.22 * max(0, 1.0 - minDist / 0.08)

        // ── Composite (bottom → top layer order) ──────────────────────────
        var result = camera

        // 1. Big ring LEFT (half off-screen left)
        if let r = bigRingCI {
            result = overlay(r, onto: result,
                             cx: leftRingCIX, cy: bigCIY,
                             size: bigSize, mirror: false, frame: frameSize)
        }

        // 2. Big ring RIGHT (half off-screen right, mirrored)
        if let r = bigRingCI {
            result = overlay(r, onto: result,
                             cx: rightRingCIX, cy: bigCIY,
                             size: bigSize, mirror: true, frame: frameSize)
        }

        // 3. Small ring (bouncing) — chỉ khi chưa game over
        if !state.isGameOver, let r = smallRingCI {
            result = overlay(r, onto: result,
                             cx: smallCIX, cy: smallCIY,
                             size: smallSize * pulse, mirror: false, frame: frameSize)
        }

        // 4. Text "I have X years to get married!" — top center
        if let txt = textImage(hitCount: state.hitCount, frameWidth: w) {
            // Center horizontally; ty gần top trong CIImage = h * 0.84 (từ bottom)
            let tx = max(0, (w - txt.extent.width) / 2)
            let ty = h * 0.84
            let positioned = txt.transformed(by: CGAffineTransform(translationX: tx, y: ty))
            result = sourceOver(positioned, on: result)
        }

        return result
    }

    // MARK: - Physics

    /// Mutates `state` in-place. Called inside lock.withLock.
    private func advancePhysics(_ s: inout PhysicsState, time: TimeInterval) {
        guard !s.isGameOver else { return }

        if !s.isStarted {
            s.x  = 0.5       // giữa corridor
            s.y  = 0.05      // gần top
            s.vx = initVelX  // drift sang phải
            s.vy = 0
            s.lastTime = time
            s.isStarted = true
            return
        }

        let dt = CGFloat(min(time - s.lastTime, 1.0 / 20.0))  // cap at 20fps slice
        s.lastTime = time

        // Gravity
        s.vy += gravity * dt

        // Integrate
        s.x += s.vx * dt
        s.y += s.vy * dt

        // Left wall bounce
        if s.x <= leftWall && s.vx < 0 {
            s.x = leftWall
            let kick = abs(s.vx) * kickFactor + 0.04
            s.vx =  abs(s.vx) * restitution   // reflect → positive (rightward)
            s.vy = -kick                        // launch upward (negative = upward in screen coords)
            s.hitCount += 1
        }

        // Right wall bounce
        if s.x >= rightWall && s.vx > 0 {
            s.x = rightWall
            let kick = abs(s.vx) * kickFactor + 0.04
            s.vx = -abs(s.vx) * restitution   // reflect → negative (leftward)
            s.vy = -kick
            s.hitCount += 1
        }

        // Game over
        if s.y > bottomBoundary {
            s.isGameOver = true
            let cb = self.onGameOver
            DispatchQueue.main.async { cb?() }
        }
    }

    // MARK: - Text rendering

    private func textImage(hitCount: Int, frameWidth: CGFloat) -> CIImage? {
        if hitCount == textCache.hitCount, let cached = textCache.image {
            return cached
        }

        let fontSize = frameWidth * 0.054
        let shadow   = makeTextShadow()

        let base: [NSAttributedString.Key: Any] = [
            .font:            UIFont.boldSystemFont(ofSize: fontSize),
            .foregroundColor: UIColor.white,
            .shadow:          shadow
        ]
        let numAttrs: [NSAttributedString.Key: Any] = [
            .font:            UIFont.boldSystemFont(ofSize: fontSize * 1.25),
            .foregroundColor: UIColor(red: 0.96, green: 0.42, blue: 0.64, alpha: 1),  // pink
            .shadow:          shadow
        ]

        let str = NSMutableAttributedString(string: "I have ", attributes: base)
        str.append(NSAttributedString(string: "\(hitCount)", attributes: numAttrs))
        str.append(NSAttributedString(string: " years to get married!", attributes: base))

        let size = str.size()
        guard size.width > 0, size.height > 0 else { return nil }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: ceil(size.width),
                                                            height: ceil(size.height)))
        let img = renderer.image { _ in str.draw(at: .zero) }

        guard let cg = img.cgImage else { return nil }
        let ci = CIImage(cgImage: cg)
        textCache = TextCache(hitCount: hitCount, image: ci)
        return ci
    }

    private func makeTextShadow() -> NSShadow {
        let s = NSShadow()
        s.shadowColor  = UIColor.black.withAlphaComponent(0.85)
        s.shadowBlurRadius = 4
        s.shadowOffset = CGSize(width: 1.5, height: 1.5)
        return s
    }

    // MARK: - Composite helpers

    /// Composite sticker PNG lên `base`.
    /// `cx/cy` là tọa độ tâm trong không gian CIImage (origin bottom-left).
    private func overlay(_ sticker: CIImage, onto base: CIImage,
                         cx: CGFloat, cy: CGFloat,
                         size: CGFloat, mirror: Bool,
                         frame: CGSize) -> CIImage {
        let ext = sticker.extent
        let maxDim = max(ext.width, ext.height)
        guard maxDim > 0 else { return base }

        var t = CGAffineTransform(scaleX: size / maxDim, y: size / maxDim)
        if mirror {
            t = t.scaledBy(x: -1, y: 1).translatedBy(x: -ext.width, y: 0)
        }
        let scaled = sticker.transformed(by: t)
        let tx = cx - scaled.extent.width  / 2 - scaled.extent.minX
        let ty = cy - scaled.extent.height / 2 - scaled.extent.minY
        let placed = scaled.transformed(by: CGAffineTransform(translationX: tx, y: ty))
        return sourceOver(placed, on: base)
    }

    private func sourceOver(_ top: CIImage, on base: CIImage) -> CIImage {
        guard let f = CIFilter(name: "CISourceOverCompositing") else { return base }
        f.setValue(top,  forKey: kCIInputImageKey)
        f.setValue(base, forKey: kCIInputBackgroundImageKey)
        return f.outputImage ?? base
    }

    // MARK: - Asset loader

    private static func loadCI(_ name: String) -> CIImage? {
        guard let ui = UIImage(named: name), let cg = ui.cgImage else {
            print("[WeddingRingsFilter] ⚠️ Asset '\(name)' not found")
            return nil
        }
        return CIImage(cgImage: cg)
    }
}
