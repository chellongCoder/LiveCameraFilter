import AVFoundation

/// Delegate nhận raw sample buffers từ camera/mic.
/// Được gọi trên sessionQueue (video) và audioQueue (audio) — KHÔNG phải main thread.
protocol CameraSessionDelegate: AnyObject {
    func cameraSession(_ session: CameraSession,
                       didOutputVideoBuffer sampleBuffer: CMSampleBuffer)
    func cameraSession(_ session: CameraSession,
                       didOutputAudioBuffer sampleBuffer: CMSampleBuffer)
}

final class CameraSession: NSObject {
    // MARK: - Public
    let session = AVCaptureSession()
    weak var delegate: CameraSessionDelegate?
    private(set) var currentPosition: AVCaptureDevice.Position = .back

    // MARK: - Private
    private let sessionQueue = DispatchQueue(label: "filtercamera.session",  qos: .userInitiated)
    private let videoQueue   = DispatchQueue(label: "filtercamera.video",    qos: .userInitiated)
    private let audioQueue   = DispatchQueue(label: "filtercamera.audio",    qos: .userInitiated)

    private let videoOutput = AVCaptureVideoDataOutput()
    private let audioOutput = AVCaptureAudioDataOutput()

    private var isConfigured = false

    // MARK: - Setup

    func configureIfNeeded() async {
        guard !isConfigured else { return }
        await withCheckedContinuation { continuation in
            sessionQueue.async { [weak self] in
                self?.configure()
                continuation.resume()
            }
        }
    }

    private func configure() {
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720   // 720p — dễ process hơn 1080p cho filter

        // Video input
        addVideoInput(position: .back)

        // Audio input
        if let audioDevice = AVCaptureDevice.default(for: .audio),
           let audioInput  = try? AVCaptureDeviceInput(device: audioDevice),
           session.canAddInput(audioInput) {
            session.addInput(audioInput)
        }

        // Video data output (raw frames → FilterEngine)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
        }
        // Đặt orientation portrait cho connection (iOS 16 compat)
        if let conn = videoOutput.connection(with: .video) {
            setPortraitOrientation(on: conn)
        }

        // Audio data output (raw audio → VideoRecorder)
        audioOutput.setSampleBufferDelegate(self, queue: audioQueue)
        if session.canAddOutput(audioOutput) {
            session.addOutput(audioOutput)
        }

        session.commitConfiguration()
        isConfigured = true
    }

    @discardableResult
    private func addVideoInput(position: AVCaptureDevice.Position) -> Bool {
        session.inputs
            .compactMap { $0 as? AVCaptureDeviceInput }
            .filter { $0.device.hasMediaType(.video) }
            .forEach { session.removeInput($0) }

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input  = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return false }

        session.addInput(input)
        currentPosition = position
        return true
    }

    // MARK: - Lifecycle

    func start() {
        sessionQueue.async { [weak self] in
            guard let self, !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    // MARK: - Flip camera

    func flipCamera() {
        let next: AVCaptureDevice.Position = currentPosition == .back ? .front : .back
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            self.addVideoInput(position: next)
            // Re-apply orientation sau khi đổi input
            if let conn = self.videoOutput.connection(with: .video) {
                self.setPortraitOrientation(on: conn)
            }
            self.session.commitConfiguration()
        }
    }

    // MARK: - Orientation helper

    /// Portrait orientation — iOS 16 dùng `videoOrientation`, iOS 17+ dùng `videoRotationAngle`.
    private func setPortraitOrientation(on conn: AVCaptureConnection) {
        if #available(iOS 17.0, *) {
            if conn.isVideoRotationAngleSupported(90) {
                conn.videoRotationAngle = 90
            }
        } else {
            if conn.isVideoOrientationSupported {
                conn.videoOrientation = .portrait
            }
        }
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate + AudioDelegate

extension CameraSession: AVCaptureVideoDataOutputSampleBufferDelegate,
                         AVCaptureAudioDataOutputSampleBufferDelegate {

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        if output is AVCaptureAudioDataOutput {
            delegate?.cameraSession(self, didOutputAudioBuffer: sampleBuffer)
        } else {
            delegate?.cameraSession(self, didOutputVideoBuffer: sampleBuffer)
        }
    }

    func captureOutput(_ output: AVCaptureOutput,
                       didDrop sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        // Frame drop — acceptable, no action needed
    }
}
