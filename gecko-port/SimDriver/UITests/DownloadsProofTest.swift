// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Downloads: load `gecko-port/proof/downloads.html`, tap each download link and wait for the
/// browser's "download completed" toast naming the file, then open the Downloads panel from the
/// last toast. Saves `1-page.png`, `<n>-done.png` per link, and `panel.png`.
///
/// Environment (pass to xcodebuild with a `TEST_RUNNER_` prefix):
/// - `DL_BUNDLE`, `DL_ARGS`: as `PROOF_BUNDLE` and `PROOF_ARGS` in `EngineProofTest`.
/// - `DL_URL`: the page as served to the simulator.
/// - `DL_TAPS`: where the links are, as fractions of the screen, separated by `;`.
/// - `DL_NAMES`: the file name each link should save as, separated by `;`.
/// - `DL_PANEL_BUTTON`: label of the toast's button that opens the Downloads panel.
/// - `DL_DIR`: folder for the screenshots.
final class DownloadsProofTest: XCTestCase {
    func testDownloads() throws {
        let env = ProcessInfo.processInfo.environment
        guard let bundle = env["DL_BUNDLE"] else { throw XCTSkip("DL_BUNDLE not set") }
        let url = try XCTUnwrap(env["DL_URL"])
        let dir = try XCTUnwrap(env["DL_DIR"])
        let taps = try XCTUnwrap(env["DL_TAPS"]).split(separator: ";").map(String.init)
        let names = try XCTUnwrap(env["DL_NAMES"]).split(separator: ";").map(String.init)
        XCTAssertEqual(taps.count, names.count, "DL_TAPS and DL_NAMES differ in length")
        func shot(_ name: String) throws { try saveScreenshot(to: dir + "/" + name) }

        let app = XCUIApplication(bundleIdentifier: bundle)
        app.launchArguments = env["DL_ARGS"]?.split(separator: " ").map(String.init) ?? []
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        sleep(3)

        app.typeIntoFirstField(url)
        sleep(6)
        try shot("1-page.png")

        for (index, (tap, name)) in zip(taps, names).enumerated() {
            app.tap(normalized: tap)
            let toast = app.staticTexts[name]
            XCTAssertTrue(toast.waitForExistence(timeout: 15), "no completed toast for \(name)")
            try shot("\(index + 2)-done.png")
            if index < taps.count - 1 {
                sleep(5)
            }
        }

        let panelButton = app.buttons[env["DL_PANEL_BUTTON"] ?? "Downloads"].firstMatch
        XCTAssertTrue(panelButton.waitForExistence(timeout: 3), "no Downloads button on the toast")
        panelButton.tap()
        sleep(3)
        try shot("panel.png")
        for name in names {
            XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 3), "\(name) not in the Downloads panel")
        }
    }
}
