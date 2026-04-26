import Foundation
import Photos

enum PhotoLibrarySaver {
    static func saveVideo(at url: URL) async throws {
        let authorized = await PermissionManager.requestPhotoLibraryAddAccess()
        guard authorized else {
            throw PhotoLibrarySaveError.notAuthorized
        }

        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }
}

enum PhotoLibrarySaveError: Error {
    case notAuthorized
}
