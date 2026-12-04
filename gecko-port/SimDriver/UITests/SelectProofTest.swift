// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Dropdowns: load `gecko-port/proof/select.html`, pick an option in its single `<select>`, then
/// add one in its multiple `<select>` and tap Done. The page prints the values. Saves
/// `1-page.png`, `2-single-open.png`, `3-single-picked.png`, `4-multiple-open.png`,
/// `5-multiple-done.png`.
///
/// Environment (pass to xcodebuild with a `TEST_RUNNER_` prefix):
/// - `SELECT_BUNDLE`, `SELECT_ARGS`: as `PROOF_BUNDLE` and `PROOF_ARGS` in `EngineProofTest`.
/// - `SELECT_URL`: the page as served to the simulator.
/// - `SELECT_TAPS`: where the single and the multiple `<select>` are, as fractions of the screen,
///   separated by `;`.
/// - `SELECT_SINGLE_PICK`, `SELECT_MULTIPLE_PICK`: option labels to tap, e.g. `Orange` and `Wed`.
/// - `SELECT_DIR`: folder for the screenshots.
final class SelectProofTest: XCTestCase {
    func testSelects() throws {
        let env = ProcessInfo.processInfo.environment
        guard let bundle = env["SELECT_BUNDLE"] else { throw XCTSkip("SELECT_BUNDLE not set") }
        let url = try XCTUnwrap(env["SELECT_URL"])
        let dir = try XCTUnwrap(env["SELECT_DIR"])
        let taps = try XCTUnwrap(env["SELECT_TAPS"]).split(separator: ";").map(String.init)
        XCTAssertEqual(taps.count, 2, "SELECT_TAPS needs two points")
        func shot(_ name: String) throws { try saveScreenshot(to: dir + "/" + name) }

        let app = XCUIApplication(bundleIdentifier: bundle)
        app.launchArguments = env["SELECT_ARGS"]?.split(separator: " ").map(String.init) ?? []
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        sleep(3)

        app.typeIntoFirstField(url)
        sleep(6)
        try shot("1-page.png")

        app.tap(normalized: taps[0])
        sleep(2)
        try shot("2-single-open.png")
        let single = app.cells.staticTexts[env["SELECT_SINGLE_PICK"] ?? "Orange"]
        XCTAssertTrue(single.waitForExistence(timeout: 3), "no picker for the single select")
        single.tap()
        sleep(2)
        try shot("3-single-picked.png")

        app.tap(normalized: taps[1])
        sleep(2)
        try shot("4-multiple-open.png")
        let multiple = app.cells.staticTexts[env["SELECT_MULTIPLE_PICK"] ?? "Wed"]
        XCTAssertTrue(multiple.waitForExistence(timeout: 3), "no picker for the multiple select")
        multiple.tap()
        app.navigationBars.buttons["Done"].tap()
        sleep(2)
        try shot("5-multiple-done.png")
    }
}
