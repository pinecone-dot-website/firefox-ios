// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Find in page: load `gecko-port/proof/find.html`, open the find bar from the main menu, type
/// `FIND_TEXT`, then go to the next match with the find bar's Next button. Saves `1-page.png`, `2-found.png`,
/// `3-next.png`, and checks the find bar's count (`1 of <n>`, then `2 of <n>`).
///
/// Environment (pass to xcodebuild with a `TEST_RUNNER_` prefix):
/// - `FIND_BUNDLE`, `FIND_ARGS`: as `PROOF_BUNDLE` and `PROOF_ARGS` in `EngineProofTest`.
/// - `FIND_URL`: the page as served to the simulator.
/// - `FIND_TEXT`: what to search for.
/// - `FIND_TOTAL`: the expected number of matches.
/// - `FIND_DIR`: folder for the screenshots.
/// - `FIND_ATTACH`: set to drive an already-running app instead of launching it.
final class FindProofTest: XCTestCase {
    func testFindInPage() throws {
        let env = ProcessInfo.processInfo.environment
        guard let bundle = env["FIND_BUNDLE"] else { throw XCTSkip("FIND_BUNDLE not set") }
        let url = try XCTUnwrap(env["FIND_URL"])
        let text = try XCTUnwrap(env["FIND_TEXT"])
        let total = try XCTUnwrap(env["FIND_TOTAL"])
        let dir = try XCTUnwrap(env["FIND_DIR"])
        func shot(_ name: String) throws { try saveScreenshot(to: dir + "/" + name) }

        let app = XCUIApplication(bundleIdentifier: bundle)
        app.launchArguments = env["FIND_ARGS"]?.split(separator: " ").map(String.init) ?? []
        if env["FIND_ATTACH"] != nil {
            app.activate()
        } else {
            app.launch()
        }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        sleep(3)
        try shot("0-launch.png")

        app.typeIntoFirstField(url)
        sleep(6)
        try shot("1-page.png")

        app.buttons["TabToolbar.menuButton"].tap()
        sleep(1)
        try shot("1b-menu.png")
        let findItem = app.descendants(matching: .any)["MainMenu.FindInPage"].firstMatch
        XCTAssertTrue(findItem.waitForExistence(timeout: 5), "no Find in Page menu item")
        findItem.tap()
        sleep(2)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "no find field")
        field.typeText(text)
        sleep(3)
        try shot("2-found.png")
        XCTAssertTrue(app.staticTexts["1 of \(total)"].waitForExistence(timeout: 3), "no 1 of \(total)")

        app.buttons["find.nextButton"].tap()
        sleep(2)
        try shot("3-next.png")
        XCTAssertTrue(app.staticTexts["2 of \(total)"].waitForExistence(timeout: 3), "no 2 of \(total)")
    }
}
