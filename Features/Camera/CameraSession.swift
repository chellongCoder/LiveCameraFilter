import AVFoundation

final class CameraSession {
    let session = AVCaptureSession()
    let movieOutput = AVCaptureMovieFileOutput()

    private let sessionQueue = DispatchQueue(label: "filtercamera.session", qos: .userInitiated)
    private var isConfigured = false
    private(set) var currentPosition: AVCaptureDevice.Position = .back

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
        session.sessionPreset = .high

        // Video input
        addVideoInput(position: .back)

        // Audio input
        if let audioDevice = AVCaptureDevice.default(for: .audio),
           let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
           session.canAddInput(audioInput) {
            session.addInput(audioInput)
        }

        // Movie file output
        if session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }

        session.commitConfiguration()
        isConfigured = true
    }

    @discardableResult
    private func addVideoInput(position: AVCaptureDevice.Position) -> Bool {
        // Remove existing video inputs
        session.inputs
            .compactMap { $0 as? AVCaptureDeviceInput }
            .filter { $0.device.hasMediaType(.video) }
            .forEach { session.removeInput($0) }

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: device),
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

    // MARK: - Flip camera (Phase 3 ready)

    func flipCamera() {
        let next: AVCaptureDevice.Position = currentPosition == .back ? .front : .back
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            self.addVideoInput(position: next)
            self.session.commitConfiguration()
        }
    }
}
