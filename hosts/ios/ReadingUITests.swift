import XCTest

final class ReadingUITests: XCTestCase {
  @MainActor
  func testSwitchActivationAndBannerHitArea() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launch()
    let toggle = app.switches["progress"].firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout: 10))
    XCTAssertTrue(toggle.label.contains("Show statistics"))
    let metric = app.staticTexts["0%"].firstMatch
    XCTAssertTrue(metric.waitForExistence(timeout: 4))
    toggle.tap()
    XCTAssertTrue(metric.waitForNonExistence(timeout: 4))
    toggle.tap()
    XCTAssertTrue(metric.waitForExistence(timeout: 4))
    app.buttons["log"].firstMatch.tap()
    let undo = app.buttons["last"].firstMatch
    XCTAssertTrue(undo.waitForExistence(timeout: 4))
    XCTAssertGreaterThanOrEqual(undo.frame.width, 43.9)
    XCTAssertGreaterThanOrEqual(undo.frame.height, 43.9)
    undo.tap()
    XCTAssertTrue(metric.waitForExistence(timeout: 4))
  }

  @MainActor
  func testStyledSheetButtonHitAreaAndCancellation() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launch()
    let log = app.buttons["log"].firstMatch
    XCTAssertTrue(log.waitForExistence(timeout: 10))
    log.tap()
    app.buttons["show_history"].firstMatch.tap()
    let clear = app.buttons["reset"].firstMatch
    XCTAssertTrue(clear.waitForExistence(timeout: 6))
    XCTAssertGreaterThanOrEqual(clear.frame.height, 44)
    XCTAssertGreaterThan(clear.frame.width, 140)
    clear.coordinate(withNormalizedOffset: CGVector(dx: 0.10, dy: 0.20)).tap()
    let cancel = app.buttons["Keep entries"].firstMatch
    XCTAssertTrue(cancel.waitForExistence(timeout: 4))
    cancel.tap()
    XCTAssertTrue(app.buttons["entry-1"].firstMatch.waitForExistence(timeout: 4))
  }

  @MainActor
  func testControlledTextField() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--inventory-test"]
    app.launch()
    let query = app.textFields["query"].firstMatch
    XCTAssertTrue(query.waitForExistence(timeout: 10))
    XCTAssertEqual(query.label, "Search")
    XCTAssertFalse(app.textFields["fixed"].firstMatch.isEnabled)
    query.tap()
    query.typeText("1234")
    XCTAssertTrue(app.staticTexts["Events: query=1234"].waitForExistence(timeout: 5))
    query.typeText(XCUIKeyboardKey.delete.rawValue + "5")
    XCTAssertTrue(app.staticTexts["Events: query=1235"].waitForExistence(timeout: 5))
    XCTAssertEqual(query.value as? String, "1235")
  }

  @MainActor
  func testInventoryConfirmationDispatchesOnlyTheAcceptedRow() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--inventory-test"]
    app.launch()
    let open = app.buttons["open"].firstMatch
    XCTAssertTrue(open.waitForExistence(timeout: 10))
    open.tap()
    let first = app.buttons["part-0"].firstMatch
    XCTAssertTrue(first.waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["part-1"].firstMatch.isEnabled)
    first.tap()
    let keep = app.buttons["Keep"].firstMatch
    XCTAssertTrue(keep.waitForExistence(timeout: 4))
    keep.tap()
    first.tap()
    let remove = app.buttons["Remove"].firstMatch
    XCTAssertTrue(remove.waitForExistence(timeout: 4))
    remove.tap()
    app.buttons["Done"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["Events: part-0"].waitForExistence(timeout: 4))
  }

  @MainActor
  func testSinglePagedEntryReturnsToEmptyHistory() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launch()
    let log = app.buttons["log"].firstMatch
    XCTAssertTrue(log.waitForExistence(timeout: 10))
    log.tap()
    XCTAssertTrue(app.staticTexts["33%"].waitForExistence(timeout: 4))
    app.buttons["show_history"].firstMatch.tap()
    let entry = app.buttons["entry-1"].firstMatch
    XCTAssertTrue(entry.waitForExistence(timeout: 6))
    entry.tap()
    let marked = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Entry 1 bookmarked")).firstMatch
    XCTAssertTrue(marked.waitForExistence(timeout: 4))
    app.buttons["Undo last entry"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["No entries yet"].waitForExistence(timeout: 4))
    XCTAssertFalse(entry.exists)
  }

  @MainActor
  func testRepeatedLoggingUpdatesValues() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launch()
    let log = app.buttons["log"].firstMatch
    XCTAssertTrue(log.waitForExistence(timeout: 10))
    log.tap()
    XCTAssertTrue(app.staticTexts["33%"].waitForExistence(timeout: 4))
    XCTAssertTrue(app.staticTexts["20 pages to your goal"].exists)
    log.tap()
    log.tap()
    XCTAssertTrue(app.staticTexts["100%"].waitForExistence(timeout: 4))
    XCTAssertTrue(app.staticTexts["Goal reached"].exists)
    XCTAssertFalse(app.staticTexts["33%"].exists)
    XCTAssertFalse(app.staticTexts["66%"].exists)
    XCTAssertTrue(log.isHittable)
    app.buttons["last"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["66%"].waitForExistence(timeout: 4))
    XCTAssertTrue(app.staticTexts["10 pages to your goal"].exists)
    XCTAssertFalse(app.staticTexts["100%"].exists)
  }

  @MainActor
  func testLiveValueBurst() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--log-burst"]
    app.launch()
    XCTAssertTrue(app.staticTexts["1333%"].waitForExistence(timeout: 15))
    XCTAssertTrue(app.staticTexts["400 pages"].exists)
    XCTAssertFalse(app.staticTexts["390 pages"].exists)
    XCTAssertFalse(app.staticTexts["1300%"].exists)
    app.buttons["log"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["410 pages"].waitForExistence(timeout: 4))
    XCTAssertTrue(app.staticTexts["1366%"].exists)
  }

  @MainActor
  func testToggleBookmarkAndUndo() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--sample-history"]
    app.launch()
    let second = app.buttons["entry-2999"].firstMatch
    XCTAssertTrue(second.waitForExistence(timeout: 10))
    second.tap()
    let status = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Entry 2999 bookmarked")).firstMatch
    XCTAssertTrue(status.waitForExistence(timeout: 4))
    let screenshot = XCTAttachment(screenshot: app.screenshot())
    screenshot.name = "Bookmarked entry"
    screenshot.lifetime = .keepAlways
    add(screenshot)
    second.tap()
    let initial = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "3000 entries")).firstMatch
    XCTAssertTrue(initial.waitForExistence(timeout: 4))
    app.buttons["entry-3000"].firstMatch.tap()
    app.buttons["Undo last entry"].firstMatch.tap()
    let after = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "2999 entries")).firstMatch
    XCTAssertTrue(after.waitForExistence(timeout: 4))
    XCTAssertTrue(second.isHittable)
  }
}
