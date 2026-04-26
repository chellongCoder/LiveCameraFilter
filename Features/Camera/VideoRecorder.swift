import AVFoundation
import Foundation

final class VideoRecorder: NSObject {
    private var completion: ((Result<URL, Error>) -> Void)?

    // MARK: - Control

    func startRecording(output: AVCaptureMovieFileOutput, to url: URL) {
        // Clean up any previous file
        try? FileManager.default.removeItem(at: url)
        output.startRecording(to: url, recordingDelegate: self)
    }

    func stopRecording(
        output: AVCaptureMovieFileOutput,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        self.completion = completion
        output.stopRecording()
    }
}

// MARK: - AVCaptureFileOutputRecordingDelegate

extension VideoRecorder: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        if let error {
            completion?(.failure(error))
        } else {
            completion?(.success(outputFileURL))
        }
        completion = nil
    }
}
