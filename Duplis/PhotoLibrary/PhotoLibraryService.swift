import Photos
import UIKit

final class PhotoLibraryService {
    func savePhotoData(_ data: Data, completion: @escaping (Result<Void, Error>) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    completion(.failure(PhotoLibraryError.addPermissionDenied))
                }
                return
            }

            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            } completionHandler: { success, error in
                DispatchQueue.main.async {
                    if success {
                        completion(.success(()))
                    } else {
                        completion(.failure(error ?? PhotoLibraryError.saveFailed))
                    }
                }
            }
        }
    }
}

enum PhotoLibraryError: LocalizedError {
    case addPermissionDenied
    case saveFailed

    var errorDescription: String? {
        switch self {
        case .addPermissionDenied:
            "Allow Duplis to add photos in Settings before capturing."
        case .saveFailed:
            "The photo could not be saved to your library."
        }
    }
}

