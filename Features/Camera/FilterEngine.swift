import AVFoundation
import CoreImage
import Metal

/// Orchestrates GPU compositing pipeline.
///
/// Flow mỗi video frame:
///   CMSampleBuffer → CVPixelBuffer → CIImage (rotated portrait) → StickerFilter.compose()
///   → CIImage (filtered, clamped to frame) → MetalPreviewView / VideoRecorder
final class FilterEngine {

    // MARK: - Public

    let context: CIContext
    var current: any StickerFilter
    var onGameOver: (() -> Void)? { didSet { wireCurrent() } }

    // MARK: - Private

    private var recordStartPTS: CMTime?

    // MARK: - Init

    init() {
        if let device = MTLCreateSystemDefaultDevice() {
            context = CIContext(mtlDevice: device, options: [.cacheIntermediates: false])
        } else {
            context = CIContext(options: [.useSoftwareRenderer: true])
        }
        current = WeddingRingsFilter()
    }

    // MARK: - Recording lifecycle

    func startRecording(at pts: CMTime) {
        recordStartPTS = pts
        current.reset()
    }

    func stopRecording() { recordStartPTS = nil }

    func resetFilter() { current.reset() }

    // MARK: - Frame processing

    /// Trả CIImage đã composite (portrait, extent == frame bounds).
    /// Returns nil nếu pixel buffer không lấy được.
    func process(sampleBuffer: CMSampleBuffer) -> CIImage? {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return nil }

        // ── 1. Tạo CIImage từ pixel buffer ─────────────────────────────
        var camera = CIImage(cvPixelBuffer: pixelBuffer)

        // ── 2. Rotate landscape → portrait ─────────────────────────────
        // AVCaptureVideoDataOutput trên một số device / iOS version trả về
        // pixel buffer LANDSCAPE (1280×720) dù đã set videoOrientation = .portrait.
        // Detect và rotate nếu cần.
        let pbW = CVPixelBufferGetWidth(pixelBuffer)
        let pbH = CVPixelBufferGetHeight(pixelBuffer)
        if pbW > pbH {
            // Back camera: rotate 90° CW → portrait (720×1280)
            camera = camera.oriented(.right)
        }

        // ── 3. Tính frameSize từ CIImage đã rotate ─────────────────────
        let frameSize = CGSize(width: camera.extent.width, height: camera.extent.height)

        // ── 4. Tính animation time ──────────────────────────────────────
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        let time: TimeInterval
        if let start = recordStartPTS, start.isValid {
            time = CMTimeSubtract(pts, start).seconds
        } else {
            time = CACurrentMediaTime()
        }

        // ── 5. Composite filter ──────────────────────────────────────────
        let composited = current.compose(camera: camera, time: time, frameSize: frameSize)

        // ── 6. Clamp về đúng kích thước frame (tránh extent overflow) ───
        return composited.cropped(to: CGRect(origin: .zero, size: frameSize))
    }

    // MARK: - Private

    private func wireCurrent() {
        (current as? WeddingRingsFilter)?.onGameOver = onGameOver
    }
}
