import XCTest

final class ProgressUITests: XCTestCase {
  @MainActor
  func testProgressIsReadableThroughTheNativeAccessibilityTree() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "org.dengui.preview.pprogress")
    app.launch()
    defer { app.terminate() }

    let transfer = app.progressIndicators["transfer"].firstMatch
    let indicators = app.activityIndicators
    let scan = indicators["queue"].firstMatch
    XCTAssertTrue(transfer.waitForExistence(timeout: 8))
    XCTAssertEqual(transfer.label, "Photo upload")
    XCTAssertEqual(transfer.value as? String, "25%")
    XCTAssertEqual(scan.label, "Library scan")
    XCTAssertEqual(scan.value as? String, "Preparing")
    let advance = app.buttons["advance"].firstMatch
    for expected in ["50%", "75%", "100%"] {
      advance.tap()
      XCTAssertEqual(transfer.value as? String, expected)
    }
    XCTAssertFalse(advance.isEnabled)
    app.buttons["reset"].firstMatch.tap()
    XCTAssertEqual(indicators["transfer"].firstMatch.value as? String, "…")
    XCTAssertTrue(advance.isEnabled)
    advance.tap()
    XCTAssertEqual(transfer.value as? String, "25%")
  }
}
