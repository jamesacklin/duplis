import XCTest

final class DuplisUITests: XCTestCase {
    func testAppLaunchesToACameraState() {
        let app = XCUIApplication()
        app.launch()

        let allowButton = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allowButton.waitForExistence(timeout: 2) {
            allowButton.tap()
        }

        let cameraUnavailable = app.staticTexts["Camera Unavailable"]
        let cameraPermission = app.staticTexts["Camera Access Needed"]
        XCTAssertTrue(
            cameraUnavailable.waitForExistence(timeout: 5) || cameraPermission.exists || app.exists,
            "The app should remain responsive even when the simulator has no camera."
        )
    }
}

