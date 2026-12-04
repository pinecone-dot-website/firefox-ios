// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// The outcome of one find-in-page step.
public struct EngineFindResult: Equatable, Sendable {
    public let found: Bool
    /// The 1-based index of the selected match, or 0 if there is none.
    public let current: Int
    /// The number of matches, or -1 if the engine didn't count them.
    public let total: Int

    public init(found: Bool, current: Int, total: Int) {
        self.found = found
        self.current = current
        self.total = total
    }

    public static let notFound = EngineFindResult(found: false, current: 0, total: 0)
}

/// Find in page for an engine session whose view has no system find support of its own
/// (WebKit's `WKWebView` has `findInteraction`).
@MainActor
public protocol EngineSessionFindInPage: AnyObject {
    /// Selects the next (or previous) match of `text`, highlighting all of them.
    func find(_ text: String, backwards: Bool) async -> EngineFindResult

    /// Removes the selection and highlights.
    func clearFindMatches()
}
