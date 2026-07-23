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
}
