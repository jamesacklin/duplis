import CoreGraphics
import Foundation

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

enum CameraPosition: String, Equatable {
    case back
    case front
}

enum CameraFlashMode: String, CaseIterable, Identifiable {
    case off
    case auto
    case on

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

enum CameraTimer: Int, CaseIterable, Identifiable {
    case off = 0
    case three = 3
    case ten = 10

    var id: Int { rawValue }
    var label: String { self == .off ? "Off" : "\(rawValue)s" }
}

enum CaptureAspectRatio: String, CaseIterable, Identifiable {
    case fourThree
    case sixteenNine
    case square

    var id: String { rawValue }
    var label: String {
        switch self {
        case .fourThree: "4:3"
        case .sixteenNine: "16:9"
        case .square: "1:1"
        }
    }

    var ratio: CGFloat {
        switch self {
        case .fourThree: 4 / 3
        case .sixteenNine: 16 / 9
        case .square: 1
        }
    }
}

struct ZoomPreset: Identifiable, Equatable {
    let factor: CGFloat

    var id: String { String(format: "%.2f", factor) }
    var label: String {
        factor < 1 ? String(format: "%.1fx", factor) : String(format: "%.0fx", factor)
    }
}

struct CameraControlState {
    let position: CameraPosition
    let zoomFactor: CGFloat
    let minimumZoomFactor: CGFloat
    let maximumZoomFactor: CGFloat
    let minimumExposureBias: Float
    let maximumExposureBias: Float
    let exposureBias: Float
    let hasFlash: Bool

    var zoomPresets: [ZoomPreset] {
        let candidates: [CGFloat] = [0.5, 1, 2, 3, 5]
        return candidates
            .filter { $0 >= minimumZoomFactor && $0 <= maximumZoomFactor }
            .map { ZoomPreset(factor: $0) }
    }
}
