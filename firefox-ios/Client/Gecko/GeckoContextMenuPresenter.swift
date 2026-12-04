// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

#if GECKO_ENGINE
import UIKit

/// Shows a menu at a point on request. Gecko detects long presses itself, and UIKit only opens
/// context menus from its own gesture, so this calls `UIContextMenuInteraction`'s private
/// `_presentMenuAtLocation:`, falling back to the public edit menu if that ever disappears.
@MainActor
final class GeckoContextMenuPresenter: NSObject {
    private typealias PresentAtLocation = @convention(c) (AnyObject, Selector, CGPoint) -> Void
    private static let presentSelector = NSSelectorFromString("_presentMenuAtLocation:")

    /// Covers the engine view without taking touches; the interactions live on it.
    private let anchor: UIView = {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return view
    }()
    private lazy var contextInteraction = UIContextMenuInteraction(delegate: self)
    private var editInteraction: UIInteraction?
    private var menu: UIMenu?
    private var location: CGPoint = .zero

    func present(_ menu: UIMenu, at point: CGPoint, in view: UIView) {
        if anchor.superview !== view {
            anchor.frame = view.bounds
            view.addSubview(anchor)
            anchor.addInteraction(contextInteraction)
        }
        view.bringSubviewToFront(anchor)
        self.menu = menu
        location = point

        if let method = contextInteraction.method(for: Self.presentSelector),
           contextInteraction.responds(to: Self.presentSelector) {
            let present = unsafeBitCast(method, to: PresentAtLocation.self)
            present(contextInteraction, Self.presentSelector, point)
        } else if #available(iOS 16.0, *) {
            presentEditMenu(at: point)
        }
    }

    @available(iOS 16.0, *)
    private func presentEditMenu(at point: CGPoint) {
        let interaction = editInteraction as? UIEditMenuInteraction ?? UIEditMenuInteraction(delegate: self)
        if editInteraction == nil {
            anchor.addInteraction(interaction)
            editInteraction = interaction
        }
        interaction.presentEditMenu(with: UIEditMenuConfiguration(identifier: nil, sourcePoint: point))
    }

    /// A clear dot at the press location, so UIKit lifts nothing and anchors the menu there.
    private func pressPreview() -> UITargetedPreview {
        let dot = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        let parameters = UIPreviewParameters()
        parameters.backgroundColor = .clear
        return UITargetedPreview(view: dot,
                                 parameters: parameters,
                                 target: UIPreviewTarget(container: anchor, center: location))
    }
}

extension GeckoContextMenuPresenter: UIContextMenuInteractionDelegate {
    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
        guard let menu else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu }
    }

    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configuration: UIContextMenuConfiguration,
                                highlightPreviewForItemWithIdentifier identifier: any NSCopying) -> UITargetedPreview? {
        return pressPreview()
    }

    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configuration: UIContextMenuConfiguration,
                                dismissalPreviewForItemWithIdentifier identifier: any NSCopying) -> UITargetedPreview? {
        return pressPreview()
    }

    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                willEndFor configuration: UIContextMenuConfiguration,
                                animator: (any UIContextMenuInteractionAnimating)?) {
        menu = nil
    }
}

@available(iOS 16.0, *)
extension GeckoContextMenuPresenter: @preconcurrency UIEditMenuInteractionDelegate {
    func editMenuInteraction(_ interaction: UIEditMenuInteraction,
                             menuFor configuration: UIEditMenuConfiguration,
                             suggestedActions: [UIMenuElement]) -> UIMenu? {
        return menu
    }
}
#endif
