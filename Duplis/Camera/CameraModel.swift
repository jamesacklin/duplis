import Foundation
import PhotosUI
import SwiftUI
import UIKit

@MainActor
final class CameraModel: ObservableObject {
    @Published private(set) var authorization: CameraAuthorization
    @Published private(set) var sessionState: CameraSessionState = .idle
    @Published private(set) var referenceImage: UIImage?
    @Published private(set) var referenceOpacity: CGFloat = 0.5
    @Published var isReferenceVisible = true
    @Published private(set) var opacityHUDText: String?

    let service = CameraService()

    init() {
        authorization = service.authorization
        service.onSessionStateChanged = { [weak self] state in
            self?.sessionState = state
        }
    }

    func start() {
        authorization = service.authorization
        switch authorization {
        case .authorized:
            service.start()
        case .notDetermined:
            service.requestAuthorization { [weak self] authorization in
                self?.authorization = authorization
                if authorization == .authorized {
                    self?.service.start()
                }
            }
        case .denied, .restricted:
            break
        }
    }

    func stop() {
        service.stop()
    }

    func loadReference(from item: PhotosPickerItem?) async {
        guard let item else { return }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                return
            }
            setReferenceImage(image)
        } catch {
            sessionState = .unavailable("The selected reference photo could not be loaded.")
        }
    }

    func setReferenceImage(_ image: UIImage) {
        referenceImage = image.normalizedOrientation()
        referenceOpacity = 0.5
        isReferenceVisible = true
    }

    func clearReference() {
        referenceImage = nil
        opacityHUDText = nil
    }

    func setReferenceOpacity(_ opacity: CGFloat, showsHUD: Bool = true) {
        referenceOpacity = Self.clampedOpacity(opacity)
        opacityHUDText = showsHUD ? "Opacity \(Int((referenceOpacity * 100).rounded()))%" : nil
    }

    func finishOpacityAdjustment() {
        opacityHUDText = nil
    }

    nonisolated static func clampedOpacity(_ opacity: CGFloat) -> CGFloat {
        min(max(opacity, 0.1), 0.9)
    }
}
