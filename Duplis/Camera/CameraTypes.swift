import CoreGraphics

enum CameraAuthorization: Equatable {
    case notDetermined
    case authorized
    case denied
    case restricted
}

enum CameraSessionState: Equatable {
    case idle
    case configuring
    case running
    case unavailable(String)
}

