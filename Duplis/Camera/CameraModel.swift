import Foundation

@MainActor
final class CameraModel: ObservableObject {
    @Published private(set) var authorization: CameraAuthorization
    @Published private(set) var sessionState: CameraSessionState = .idle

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
}

