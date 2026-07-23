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
