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

    func testZoomPresetsRespectDeviceLimits() {
        let state = CameraControlState(
            position: .back,
            zoomFactor: 1,
            minimumZoomFactor: 0.5,
            maximumZoomFactor: 2,
            minimumExposureBias: -2,
            maximumExposureBias: 2,
            exposureBias: 0,
            hasFlash: true
        )

        XCTAssertEqual(state.zoomPresets.map(\.factor), [0.5, 1, 2])
    }

    func testCaptureAspectRatiosAreCorrect() {
        XCTAssertEqual(CaptureAspectRatio.fourThree.ratio, 4.0 / 3.0, accuracy: 0.0001)
        XCTAssertEqual(CaptureAspectRatio.sixteenNine.ratio, 16.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual(CaptureAspectRatio.square.ratio, 1, accuracy: 0.0001)
    }
}
