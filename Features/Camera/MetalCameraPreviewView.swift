import CoreImage
import MetalKit
import SwiftUI
import UIKit

/// MTKView-based camera preview.
/// Nhận CIImage đã composite (camera + sticker filter) và render lên Metal drawable.
final class MetalPreviewView: MTKView {

    private let ciContext: CIContext
    private let commandQueue: MTLCommandQueue?   // stored once, reused every frame
    private var latestImage: CIImage?
    private let renderQueue = DispatchQueue(label: "filtercamera.metalrender", qos: .userInteractive)

    override init(frame: CGRect, device: MTLDevice?) {
        let mtlDevice    = device ?? MTLCreateSystemDefaultDevice()
        commandQueue     = mtlDevice?.makeCommandQueue()
        ciContext        = mtlDevice.map { CIContext(mtlDevice: $0, options: [.cacheIntermediates: false]) }
                         ?? CIContext(options: [.useSoftwareRenderer: true])

        super.init(frame: frame, device: mtlDevice)

        framebufferOnly = false          // cần để CIContext render vào drawable texture
        enableSetNeedsDisplay = false
        isPaused = true                  // ta tự gọi draw() khi có frame mới
        clearColor = MTLClearColorMake(0, 0, 0, 1)
        contentScaleFactor = UIScreen.main.scale
    }

    required init(coder: NSCoder) { fatalError() }

    /// Gọi từ video pipeline queue khi có frame mới. Thread-safe.
    func render(image: CIImage) {
        renderQueue.async { [weak self] in
            self?.latestImage = image
            DispatchQueue.main.async { self?.draw() }
        }
    }

    override func draw(_ rect: CGRect) {
        guard
            let drawable = currentDrawable,
            let image    = latestImage,
            let cmdBuf   = commandQueue?.makeCommandBuffer()
        else { return }

        let drawableSize = CGSize(width: drawable.texture.width,
                                  height: drawable.texture.height)

        // Scale-to-fill: tính transform để image fill drawable
        let scaleX = drawableSize.width  / image.extent.width
        let scaleY = drawableSize.height / image.extent.height
        let scale  = max(scaleX, scaleY)
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        // Crop centered
        let dx = (scaled.extent.width  - drawableSize.width)  / 2
        let dy = (scaled.extent.height - drawableSize.height) / 2
        let cropped = scaled.transformed(by: CGAffineTransform(translationX: -dx, y: -dy))

        ciContext.render(
            cropped,
            to: drawable.texture,
            commandBuffer: cmdBuf,
            bounds: CGRect(origin: .zero, size: drawableSize),
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        cmdBuf.present(drawable)
        cmdBuf.commit()
    }
}

/// SwiftUI wrapper cho MetalPreviewView.
struct MetalCameraPreviewView: UIViewRepresentable {
    let previewView: MetalPreviewView

    func makeUIView(context: Context) -> MetalPreviewView { previewView }
    func updateUIView(_ uiView: MetalPreviewView, context: Context) {}
}
