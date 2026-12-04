// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// JS dialogs: load `gecko-port/proof/dialogs.html`, then open and answer `alert()` (OK),
/// `confirm()` (Cancel) and `prompt()` (types `DIALOG_TEXT`, then OK). The page prints what each
/// call returned. Saves `1-page.png`, then `<n>-<kind>-shown.png` and `<n>-<kind>-answered.png`.
///
/// Environment (pass to xcodebuild with a `TEST_RUNNER_` prefix):
/// - `DIALOG_BUNDLE`, `DIALOG_ARGS`: as `PROOF_BUNDLE` and `PROOF_ARGS` in `EngineProofTest`.
/// - `DIALOG_URL`: the dialogs page as served to the simulator.
/// - `DIALOG_TAPS`: where the alert, confirm and prompt buttons are, as fractions of the screen,
///   separated by `;`, e.g. `0.5,0.15;0.5,0.24;0.5,0.33`.
/// - `DIALOG_TEXT`: what to type into the prompt.
/// - `DIALOG_DIR`: folder for the screenshots.
/// - `DIALOG_ATTACH`: set to drive an already-running app instead of launching it.
final class DialogsProofTest: XCTestCase {
    func testDialogs() throws {
        let env = ProcessInfo.processInfo.environment
        guard let bundle = env["DIALOG_BUNDLE"] else { throw XCTSkip("DIALOG_BUNDLE not set") }
        let url = try XCTUnwrap(env["DIALOG_URL"])
        let dir = try XCTUnwrap(env["DIALOG_DIR"])
        let taps = try XCTUnwrap(env["DIALOG_TAPS"]).split(separator: ";").map(String.init)
        XCTAssertEqual(taps.count, 3, "DIALOG_TAPS needs three points")
        func shot(_ name: String) throws { try saveScreenshot(to: dir + "/" + name) }

        let app = XCUIApplication(bundleIdentifier: bundle)
        app.launchArguments = env["DIALOG_ARGS"]?.split(separator: " ").map(String.init) ?? []
        if env["DIALOG_ATTACH"] != nil {
            app.activate()
        } else {
            app.launch()
        }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        sleep(3)

        app.typeIntoFirstField(url)
        sleep(6)
        try shot("1-page.png")

        struct Step { let kind: String; let answer: String; let text: String? }
        let steps = [
            Step(kind: "alert", answer: "OK", text: nil),
            Step(kind: "confirm", answer: "Cancel", text: nil),
            Step(kind: "prompt", answer: "OK", text: env["DIALOG_TEXT"] ?? "Eric"),
        ]
        for (index, step) in steps.enumerated() {
            let number = index + 2
            app.tap(normalized: taps[index])
            sleep(2)
            try shot("\(number)-\(step.kind)-shown.png")

            let alert = app.alerts.firstMatch
            guard alert.waitForExistence(timeout: 3) else {
                XCTFail("no dialog for \(step.kind)")
                continue
            }
            if let text = step.text {
                let field = alert.textFields.firstMatch
                XCTAssertTrue(field.waitForExistence(timeout: 2), "prompt has no text field")
                field.tap()
                let existing = field.value as? String ?? ""
                field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
                field.typeText(text)
            }
            alert.buttons[step.answer].tap()
            sleep(2)
            try shot("\(number)-\(step.kind)-answered.png")
        }
    }
}
