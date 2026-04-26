import AVKit
import Foundation

@MainActor
final class ResultViewModel: ObservableObject {
    @Published var showSaveError = false

    let videoURL: URL
    let player: AVPlayer

    init(videoURL: URL) {
        self.videoURL = videoURL
        self.player = AVPlayer(url: videoURL)
    }

    func save() async {
        do {
            try await PhotoLibrarySaver.saveVideo(at: videoURL)
        } catch {
            showSaveError = true
        }
    }
}
