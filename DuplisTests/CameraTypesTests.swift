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
