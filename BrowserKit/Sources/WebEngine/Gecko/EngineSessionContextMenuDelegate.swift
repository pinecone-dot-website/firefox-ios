// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// What a long press landed on, as the engine reports it.
public struct EngineContextMenuElement: Equatable {
    public let linkURL: URL?
    public let imageURL: URL?
    public let title: String?
    /// The press location in screen points.
    public let screenPoint: CGPoint

    public init(linkURL: URL?, imageURL: URL?, title: String?, screenPoint: CGPoint) {
        self.linkURL = linkURL
        self.imageURL = imageURL
        self.title = title
        self.screenPoint = screenPoint
    }
}

/// Optional extra for an `EngineSessionDelegate`: the engine detected a long press on page
/// content and wants the app to show its context menu. Engines whose views present menus
/// themselves (WebKit) use `onProvideContextualMenu` instead.
@MainActor
public protocol EngineSessionContextMenuDelegate: AnyObject {
    func onContextMenu(element: EngineContextMenuElement)
}
