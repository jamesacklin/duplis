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

struct CameraControlState {
    let position: CameraPosition
    let zoomFactor: CGFloat
    let minimumZoomFactor: CGFloat
    let maximumZoomFactor: CGFloat
    let hasFlash: Bool
}

enum FrameAlignmentPhase: Equatable {
    case inactive
    case needsReference
    case analyzing
    case searching
    case guiding
    case aligned
    case unavailable
}

struct FrameAlignmentGuidance: Equatable {
    let phase: FrameAlignmentPhase
    let visualOffset: CGPoint
    let scale: CGFloat
    let rotationDegrees: CGFloat
    let confidence: Float
    let instruction: String

    static let inactive = FrameAlignmentGuidance(
        phase: .inactive,
        visualOffset: .zero,
        scale: 1,
        rotationDegrees: 0,
        confidence: 0,
        instruction: ""
    )

    static let needsReference = FrameAlignmentGuidance(
        phase: .needsReference,
        visualOffset: .zero,
        scale: 1,
        rotationDegrees: 0,
        confidence: 0,
        instruction: "Choose a reference photo"
    )

    static let analyzing = FrameAlignmentGuidance(
        phase: .analyzing,
        visualOffset: .zero,
        scale: 1,
        rotationDegrees: 0,
        confidence: 0,
        instruction: "Analyzing the frame…"
    )

    static let searching = FrameAlignmentGuidance(
        phase: .searching,
        visualOffset: .zero,
        scale: 1,
        rotationDegrees: 0,
        confidence: 0,
        instruction: "Point toward the reference scene"
    )

    static let unavailable = FrameAlignmentGuidance(
        phase: .unavailable,
        visualOffset: .zero,
        scale: 1,
        rotationDegrees: 0,
        confidence: 0,
        instruction: "Alignment is unavailable"
    )

    static func evaluate(
        translation: CGPoint,
        imageSize: CGSize,
        scale: CGFloat,
        rotationDegrees: CGFloat,
        confidence: Float
    ) -> FrameAlignmentGuidance {
        guard imageSize.width > 0, imageSize.height > 0, confidence >= 0.2 else {
            return .searching
        }

        let normalizedTranslation = CGPoint(
            x: translation.x / imageSize.width,
            y: translation.y / imageSize.height
        )
        let visualOffset = CGPoint(
            x: -normalizedTranslation.x,
            y: normalizedTranslation.y
        )
        let translationMagnitude = hypot(normalizedTranslation.x, normalizedTranslation.y)
        let scaleDelta = scale - 1

        guard translationMagnitude < 0.45,
              scale > 0.65,
              scale < 1.5,
              abs(rotationDegrees) < 25 else {
            return .searching
        }

        let instruction: String
        let phase: FrameAlignmentPhase
        if abs(rotationDegrees) > 2.5 {
            phase = .guiding
            instruction = rotationDegrees > 0 ? "Rotate counterclockwise" : "Rotate clockwise"
        } else if abs(scaleDelta) > 0.06 {
            phase = .guiding
            instruction = scaleDelta > 0 ? "Move closer" : "Move farther away"
        } else if translationMagnitude > 0.025 {
            phase = .guiding
            instruction = directionalInstruction(for: visualOffset)
        } else {
            phase = .aligned
            instruction = "Frame aligned"
        }

        return FrameAlignmentGuidance(
            phase: phase,
            visualOffset: visualOffset,
            scale: scale,
            rotationDegrees: rotationDegrees,
            confidence: confidence,
            instruction: instruction
        )
    }

    private static func directionalInstruction(for offset: CGPoint) -> String {
        let horizontal = abs(offset.x) > 0.02
            ? (offset.x > 0 ? "right" : "left")
            : nil
        let vertical = abs(offset.y) > 0.02
            ? (offset.y > 0 ? "down" : "up")
            : nil

        switch (horizontal, vertical) {
        case let (.some(horizontal), .some(vertical)):
            return "Aim \(horizontal) and \(vertical)"
        case let (.some(horizontal), .none):
            return "Aim \(horizontal)"
        case let (.none, .some(vertical)):
            return "Aim \(vertical)"
        case (.none, .none):
            return "Hold steady"
        }
    }
}
