import AVFoundation
import Foundation

@MainActor
final class CameraViewModel: ObservableObject {
    // MARK: - Published state
    @Published var selectedDuration: RecordingDuration = .seconds15
    @Published var isRecording = false
    @Published var timeRemaining: Int = 15
    @Published var recordedVideoURL: URL?
    @Published var permissionDenied = false

    // MARK: - Dependencies
    let session: CameraSession
    private let recorder: VideoRecorder
    private let storage: UserDefaultsService

    private var countdownTask: Task<Void, Never>?

    // MARK: - Init

    init(
        session: CameraSession = CameraSession(),
        recorder: VideoRecorder = VideoRecorder(),
        storage: UserDefaultsService = .shared
    ) {
        self.session = session
        self.recorder = recorder
        self.storage = storage
        self.timeRemaining = RecordingDuration.seconds15.rawValue
    }

    // MARK: - Lifecycle

    func setup() async {
        let cameraGranted = await PermissionManager.requestCameraAccess()
        guard cameraGranted else {
            permissionDenied = true
            return
        }
        // Microphone best-effort (video still works without audio)
        _ = await PermissionManager.requestMicrophoneAccess()

        await session.configureIfNeeded()
        session.start()
    }

    func stopSession() {
        if isRecording { cancelRecording() }
        session.stop()
    }

    // MARK: - Duration

    func updateTimerForDuration() {
        guard !isRecording else { return }
        timeRemaining = selectedDuration.rawValue
    }

    // MARK: - Recording

    func toggleRecording() {
        isRecording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        guard !isRecording else { return }

        isRecording = true
        timeRemaining = selectedDuration.rawValue
        recordedVideoURL = nil

        let url = makeOutputURL()
        recorder.startRecording(output: session.movieOutput, to: url)
        beginCountdown()
    }

    private func stopRecording() {
        guard isRecording else { return }
        countdownTask?.cancel()
        countdownTask = nil

        recorder.stopRecording(output: session.movieOutput) { [weak self] result in
            guard let self else { return }
            self.isRecording = false
            switch result {
            case .success(let url):
                self.recordedVideoURL = url
            case .failure(let error):
                print("[CameraViewModel] Recording failed: \(error.localizedDescription)")
            }
        }
    }

    /// Cancel recording without navigating to Result (e.g. session teardown)
    private func cancelRecording() {
        countdownTask?.cancel()
        countdownTask = nil
        if session.movieOutput.isRecording {
            session.movieOutput.stopRecording()
        }
        isRecording = false
    }

    // MARK: - Flip camera

    func flipCamera() {
        session.flipCamera()
    }

    // MARK: - Private helpers

    private func beginCountdown() {
        countdownTask = Task { [weak self] in
            guard let self else { return }
            let total = self.selectedDuration.rawValue
            for tick in stride(from: total, through: 0, by: -1) {
                guard !Task.isCancelled else { return }
                self.timeRemaining = tick
                if tick == 0 {
                    self.stopRecording()
                    return
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func makeOutputURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("fc_\(Int(Date().timeIntervalSince1970)).mov")
    }
}
