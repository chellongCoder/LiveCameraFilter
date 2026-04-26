import AVFoundation
import CoreImage
import Foundation
import Metal
import os

@MainActor
final class CameraViewModel: ObservableObject {

    // MARK: - Published state
    @Published var selectedDuration: RecordingDuration = .seconds15
    @Published var isRecording       = false
    @Published var timeRemaining: Int = 15
    @Published var recordedVideoURL: URL?
    @Published var permissionDenied  = false

    // MARK: - Infrastructure
    let session:      CameraSession
    let filterEngine: FilterEngine
    let previewView:  MetalPreviewView

    private let recorder: VideoRecorder
    private let storage:  UserDefaultsService

    private var countdownTask: Task<Void, Never>?

    // Protected by OSAllocatedUnfairLock — accessed from videoQueue (nonisolated)
    private let writerStarted = OSAllocatedUnfairLock(initialState: false)
    private var frameSize: CGSize = CGSize(width: 720, height: 1280)

    // MARK: - Init

    init(
        session:      CameraSession       = CameraSession(),
        filterEngine: FilterEngine        = FilterEngine(),
        recorder:     VideoRecorder       = VideoRecorder(),
        storage:      UserDefaultsService = .shared
    ) {
        self.session      = session
        self.filterEngine = filterEngine
        self.recorder     = recorder
        self.storage      = storage
        self.previewView  = MetalPreviewView(frame: .zero,
                                             device: MTLCreateSystemDefaultDevice())
        self.timeRemaining = RecordingDuration.seconds15.rawValue

        session.delegate = self
        setupGameOverHandler()
    }

    // MARK: - Game over

    private func setupGameOverHandler() {
        filterEngine.onGameOver = { [weak self] in
            // Already on main queue (WeddingRingsFilter dispatches to main)
            guard let self else { return }
            if self.isRecording {
                self.stopRecording()
            }
            // Auto-reset filter after short delay so preview loops
            Task {
                try? await Task.sleep(for: .seconds(2))
                self.filterEngine.resetFilter()
            }
        }
    }

    // MARK: - Lifecycle

    func setup() async {
        let cameraGranted = await PermissionManager.requestCameraAccess()
        guard cameraGranted else {
            permissionDenied = true
            return
        }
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

        isRecording      = true
        timeRemaining    = selectedDuration.rawValue
        recordedVideoURL = nil
        writerStarted.withLock { $0 = false }

        let url = makeOutputURL()
        do {
            try recorder.startRecording(to: url, frameSize: frameSize)
        } catch {
            print("[CameraViewModel] startRecording error: \(error)")
            isRecording = false
            return
        }

        beginCountdown()
    }

    func stopRecording() {
        guard isRecording else { return }
        countdownTask?.cancel()
        countdownTask = nil
        filterEngine.stopRecording()

        recorder.stopRecording { [weak self] result in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isRecording = false
                if case .success(let url) = result {
                    self.recordedVideoURL = url
                } else if case .failure(let err) = result {
                    print("[CameraViewModel] recording error: \(err)")
                }
            }
        }
    }

    private func cancelRecording() {
        countdownTask?.cancel()
        countdownTask = nil
        recorder.cancelRecording()
        filterEngine.stopRecording()
        isRecording = false
    }

    // MARK: - Flip

    func flipCamera() { session.flipCamera() }

    // MARK: - Private

    private func beginCountdown() {
        countdownTask = Task { [weak self] in
            guard let self else { return }
            let total = self.selectedDuration.rawValue
            for tick in stride(from: total, through: 0, by: -1) {
                guard !Task.isCancelled else { return }
                await MainActor.run { self.timeRemaining = tick }
                if tick == 0 {
                    await MainActor.run { self.stopRecording() }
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

// MARK: - CameraSessionDelegate

extension CameraViewModel: CameraSessionDelegate {

    nonisolated func cameraSession(_ session: CameraSession,
                                   didOutputVideoBuffer sampleBuffer: CMSampleBuffer) {
        guard let image = filterEngine.process(sampleBuffer: sampleBuffer) else { return }

        // Live preview
        previewView.render(image: image)

        // Record if active
        guard recorder.state == .recording else { return }

        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

        // First frame of this recording: kick off AVAssetWriter session
        let needsStart = writerStarted.withLock { started -> Bool in
            if !started { started = true; return true }
            return false
        }
        if needsStart {
            filterEngine.startRecording(at: pts)
            recorder.writer?.startSession(atSourceTime: pts)
        }

        recorder.appendVideo(image: image, context: filterEngine.context, at: pts)
    }

    nonisolated func cameraSession(_ session: CameraSession,
                                   didOutputAudioBuffer sampleBuffer: CMSampleBuffer) {
        guard recorder.state == .recording else { return }
        recorder.appendAudio(sampleBuffer)
    }
}
