// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Long-press menus: load `gecko-port/proof/longpress.html`, long-press its link and its picture,
/// then pick a menu item. Saves `1-page.png`, `2-link-menu.png`, `3-image-menu.png`, `4-picked.png`.
///
/// Environment (pass to xcodebuild with a `TEST_RUNNER_` prefix):
/// - `MENU_BUNDLE`, `MENU_ARGS`: as `PROOF_BUNDLE` and `PROOF_ARGS` in `EngineProofTest`.
/// - `MENU_URL`: the long-press page as served to the simulator.
/// - `MENU_LINK_PRESS`, `MENU_IMAGE_PRESS`: where to press, as fractions of the screen.
/// - `MENU_PICK`: label of the menu item to tap after the image press, e.g. `Open in New Tab`.
/// - `MENU_DIR`: folder for the screenshots.
/// - `MENU_ATTACH`: set to drive an already-running app instead of launching it.
final class ContextMenuProofTest: XCTestCase {
    func testContextMenus() throws {
        let env = ProcessInfo.processInfo.environment
        guard let bundle = env["MENU_BUNDLE"] else { throw XCTSkip("MENU_BUNDLE not set") }
        let url = try XCTUnwrap(env["MENU_URL"])
        let dir = try XCTUnwrap(env["MENU_DIR"])
        func shot(_ name: String) throws { try saveScreenshot(to: dir + "/" + name) }

        let app = XCUIApplication(bundleIdentifier: bundle)
        app.launchArguments = env["MENU_ARGS"]?.split(separator: " ").map(String.init) ?? []
        if env["MENU_ATTACH"] != nil {
            app.activate()
        } else {
            app.launch()
        }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        sleep(3)

        app.typeIntoFirstField(url)
        sleep(6)
        try shot("1-page.png")

        let linkPress = try XCTUnwrap(env["MENU_LINK_PRESS"])
        app.coordinate(normalized: linkPress).press(forDuration: 1.2)
        sleep(2)
        try shot("2-link-menu.png")

        app.coordinate(normalized: "0.5,0.75").tap()
        sleep(2)

        let imagePress = try XCTUnwrap(env["MENU_IMAGE_PRESS"])
        app.coordinate(normalized: imagePress).press(forDuration: 1.2)
        sleep(2)
        try shot("3-image-menu.png")

        guard let pick = env["MENU_PICK"], !pick.isEmpty else { return }
        let item = app.buttons[pick].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), "no menu item \(pick)")
        item.tap()
        sleep(3)
        try shot("4-picked.png")
    }
}
