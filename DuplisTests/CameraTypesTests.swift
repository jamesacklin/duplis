import XCTest
@testable import Duplis

final class CameraTypesTests: XCTestCase {
    func testAuthorizationStatesAreDistinct() {
        XCTAssertNotEqual(CameraAuthorization.authorized, .denied)
        XCTAssertNotEqual(CameraAuthorization.notDetermined, .restricted)
    }

    func testReferenceOpacityIsClampedToSupportedRange() {
        XCTAssertEqual(CameraModel.clampedOpacity(-1), 0.1)
        XCTAssertEqual(CameraModel.clampedOpacity(1), 0.9)
        XCTAssertEqual(CameraModel.clampedOpacity(0.5), 0.5)
    }

    func testZoomReadoutUsesCompactCameraFormatting() {
        XCTAssertEqual(CameraModel.formattedZoomFactor(0.5), "0.5x")
        XCTAssertEqual(CameraModel.formattedZoomFactor(1), "1x")
        XCTAssertEqual(CameraModel.formattedZoomFactor(2.26), "2.3x")
    }

    func testCaptureAspectRatiosAreCorrect() {
        XCTAssertEqual(CaptureAspectRatio.fourThree.ratio, 4.0 / 3.0, accuracy: 0.0001)
        XCTAssertEqual(CaptureAspectRatio.sixteenNine.ratio, 16.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual(CaptureAspectRatio.square.ratio, 1, accuracy: 0.0001)
    }

    func testFirstRunTutorialCompletionPersists() {
        let suiteName = "CameraTypesTests.firstRunTutorial"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(userDefaults: defaults)
        XCTAssertFalse(settings.hasCompletedFirstRunTutorial)

        settings.completeFirstRunTutorial()

        XCTAssertTrue(settings.hasCompletedFirstRunTutorial)
        XCTAssertTrue(AppSettings(userDefaults: defaults).hasCompletedFirstRunTutorial)
    }

    func testCameraChromeAnchorsDoNotDependOnAspectRatio() {
        let topY = CameraChromeLayout.portraitTopY(containerHeight: 844, safeAreaTop: 0)
        let shutterY = CameraChromeLayout.portraitShutterY(containerHeight: 844, safeAreaBottom: 0)
        let landscapeX = CameraChromeLayout.landscapeControlX(
            containerWidth: 844,
            safeAreaLeading: 0,
            safeAreaTrailing: 0
        )

        XCTAssertEqual(topY, 63.3, accuracy: 0.001)
        XCTAssertEqual(shutterY, 780, accuracy: 0.001)
        XCTAssertEqual(landscapeX.leading, 109.72, accuracy: 0.001)
        XCTAssertEqual(landscapeX.trailing, 734.28, accuracy: 0.001)
    }

    func testLargerMismatchedReferenceAspectFillsAndCropsToStage() {
        let frame = ReferenceOverlayLayout.frame(
            imageSize: CGSize(width: 1600, height: 900),
            stageSize: CGSize(width: 390, height: 520)
        )

        XCTAssertEqual(frame.height, 520, accuracy: 0.001)
        XCTAssertEqual(frame.width, 924.444, accuracy: 0.001)
        XCTAssertEqual(frame.midX, 195, accuracy: 0.001)
        XCTAssertEqual(frame.midY, 260, accuracy: 0.001)
        XCTAssertLessThan(frame.minX, 0)
    }

    func testSmallerReferenceRemainsCenteredWithoutUpscaling() {
        let frame = ReferenceOverlayLayout.frame(
            imageSize: CGSize(width: 200, height: 160),
            stageSize: CGSize(width: 390, height: 520)
        )

        XCTAssertEqual(frame.size, CGSize(width: 200, height: 160))
        XCTAssertEqual(frame.midX, 195, accuracy: 0.001)
        XCTAssertEqual(frame.midY, 260, accuracy: 0.001)
    }

    func testFrameAlignmentEvaluatesAlignedFrame() {
        let guidance = FrameAlignmentGuidance.evaluate(
            translation: CGPoint(x: 4, y: -3),
            imageSize: CGSize(width: 400, height: 400),
            scale: 1.02,
            rotationDegrees: 1,
            confidence: 0.9
        )

        XCTAssertEqual(guidance.phase, .aligned)
        XCTAssertEqual(guidance.instruction, "Frame aligned")
    }

    func testFrameAlignmentPrioritizesRotationAndScaleGuidance() {
        let rotation = FrameAlignmentGuidance.evaluate(
            translation: .zero,
            imageSize: CGSize(width: 400, height: 400),
            scale: 1.2,
            rotationDegrees: 5,
            confidence: 0.9
        )
        let scale = FrameAlignmentGuidance.evaluate(
            translation: .zero,
            imageSize: CGSize(width: 400, height: 400),
            scale: 1.2,
            rotationDegrees: 0,
            confidence: 0.9
        )

        XCTAssertEqual(rotation.instruction, "Rotate counterclockwise")
        XCTAssertEqual(scale.instruction, "Move closer")
    }

    func testFrameAlignmentConvertsRegistrationTranslationToAimDirection() {
        let guidance = FrameAlignmentGuidance.evaluate(
            translation: CGPoint(x: -80, y: -60),
            imageSize: CGSize(width: 400, height: 400),
            scale: 1,
            rotationDegrees: 0,
            confidence: 0.9
        )

        XCTAssertEqual(guidance.phase, .guiding)
        XCTAssertEqual(guidance.instruction, "Aim right and up")
        XCTAssertEqual(guidance.visualOffset.x, 0.2, accuracy: 0.001)
        XCTAssertEqual(guidance.visualOffset.y, -0.15, accuracy: 0.001)
    }

    func testFrameAlignmentRejectsLowConfidenceResult() {
        let guidance = FrameAlignmentGuidance.evaluate(
            translation: .zero,
            imageSize: CGSize(width: 400, height: 400),
            scale: 1,
            rotationDegrees: 0,
            confidence: 0.1
        )

        XCTAssertEqual(guidance, .searching)
    }

    func testPortraitViewfinderUsesFullWidthAndSelectedAspectRatio() {
        let frame = ViewfinderLayout.frame(
            in: CGSize(width: 390, height: 844),
            aspectRatio: .fourThree
        )

        XCTAssertEqual(frame.width, 390, accuracy: 0.001)
        XCTAssertEqual(frame.height, 520, accuracy: 0.001)
        XCTAssertEqual(frame.minY, 162, accuracy: 0.001)
    }

    func testLandscapeViewfinderUsesFullHeightAndSelectedAspectRatio() {
        let frame = ViewfinderLayout.frame(
            in: CGSize(width: 844, height: 390),
            aspectRatio: .fourThree
        )

        XCTAssertEqual(frame.width, 520, accuracy: 0.001)
        XCTAssertEqual(frame.height, 390, accuracy: 0.001)
        XCTAssertEqual(frame.minX, 162, accuracy: 0.001)
    }
}
