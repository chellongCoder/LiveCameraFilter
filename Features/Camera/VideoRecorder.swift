import AVFoundation
import CoreImage
import VideoToolbox

/// Ghi video đã composite (filtered pixel buffers + raw audio) ra file .mov
/// bằng AVAssetWriter.
///
/// **Thread safety**: `appendVideo` và `appendAudio` được gọi từ các queue khác nhau
/// (videoQueue, audioQueue). AVAssetWriterInput.append là thread-safe theo Apple docs.
final class VideoRecorder {

    // MARK: - State

    enum RecordingState {
        case idle, recording, finishing
    }

    private(set) var state: RecordingState = .idle
    private(set) var writer: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var outputURL: URL?

    // MARK: - Start

    func startRecording(to url: URL, frameSize: CGSize) throws {
        guard state == .idle else { return }

        try? FileManager.default.removeItem(at: url)

        let assetWriter = try AVAssetWriter(outputURL: url, fileType: .mov)

        // Video settings — H.264, match frame size
        let videoSettings: [String: Any] = [
            AVVideoCodecKey:  AVVideoCodecType.h264,
            AVVideoWidthKey:  Int(frameSize.width),
            AVVideoHeightKey: Int(frameSize.height),
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 6_000_000,   // 6 Mbps — chất lượng tốt
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]
        let vInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        vInput.expectsMediaDataInRealTime = true

        // Pixel buffer adaptor — BGRA (match CIContext output)
        let adaptorAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey           as String: Int(frameSize.width),
            kCVPixelBufferHeightKey          as String: Int(frameSize.height)
        ]
        let adp = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: vInput,
            sourcePixelBufferAttributes: adaptorAttrs
        )

        // Audio settings — AAC stereo
        let audioSettings: [String: Any] = [
            AVFormatIDKey:         kAudioFormatMPEG4AAC,
            AVSampleRateKey:       44100,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitRateKey:   128_000
        ]
        let aInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
        aInput.expectsMediaDataInRealTime = true

        guard assetWriter.canAdd(vInput), assetWriter.canAdd(aInput) else {
            throw NSError(domain: "VideoRecorder", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "Cannot add inputs to AVAssetWriter"])
        }
        assetWriter.add(vInput)
        assetWriter.add(aInput)
        assetWriter.startWriting()

        writer    = assetWriter
        videoInput = vInput
        audioInput = aInput
        adaptor   = adp
        outputURL = url
        state     = .recording
    }

    // MARK: - Append

    /// Append một CIImage frame (đã filtered) tại presentation time.
    /// Gọi từ videoQueue — tạo pixel buffer từ adaptor pool.
    func appendVideo(image: CIImage, context: CIContext, at pts: CMTime) {
        guard state == .recording,
              let writer    = writer,
              let vInput    = videoInput,
              let adp       = adaptor,
              writer.status == .writing,
              vInput.isReadyForMoreMediaData else { return }

        // Lấy pixel buffer từ pool của adaptor
        guard let pool = adp.pixelBufferPool else { return }
        var pixelBuffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixelBuffer)
        guard let buffer = pixelBuffer else { return }

        // Render CIImage → pixel buffer (GPU)
        context.render(image, to: buffer)

        adp.append(buffer, withPresentationTime: pts)
    }

    /// Append raw audio sample buffer.
    func appendAudio(_ sampleBuffer: CMSampleBuffer) {
        guard state == .recording,
              let writer = writer,
              let aInput = audioInput,
              writer.status == .writing,
              aInput.isReadyForMoreMediaData else { return }

        aInput.append(sampleBuffer)
    }

    // MARK: - Stop

    func stopRecording(completion: @escaping (Result<URL, Error>) -> Void) {
        guard state == .recording, let writer = writer, let url = outputURL else {
            completion(.failure(NSError(domain: "VideoRecorder", code: -2,
                                        userInfo: [NSLocalizedDescriptionKey: "Not recording"])))
            return
        }
        state = .finishing
        videoInput?.markAsFinished()
        audioInput?.markAsFinished()

        writer.finishWriting { [weak self] in
            guard let self else { return }
            self.state = .idle
            if writer.status == .completed {
                completion(.success(url))
            } else {
                completion(.failure(writer.error ?? NSError(domain: "VideoRecorder", code: -3,
                                                             userInfo: nil)))
            }
            self.cleanup()
        }
    }

    func cancelRecording() {
        guard state == .recording || state == .finishing else { return }
        writer?.cancelWriting()
        state = .idle
        cleanup()
    }

    // MARK: - Private

    private func cleanup() {
        writer     = nil
        videoInput = nil
        audioInput = nil
        adaptor    = nil
        outputURL  = nil
    }
}
