// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

#if GECKO_ENGINE
import UIKit
import WebEngine

/// The system find bar for a Gecko tab, as `WKWebView.findInteraction` gives the WebKit build.
@available(iOS 16.0, *)
@MainActor
final class GeckoFindInPagePresenter: NSObject, UIFindInteractionDelegate {
    /// UIKit presents the find bar for a view that can become first responder; Gecko's own view
    /// decides that for its keyboard, so the interaction gets a view of its own.
    private final class Anchor: UIView {
        override var canBecomeFirstResponder: Bool { true }
    }

    private let anchor: Anchor = {
        let view = Anchor()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return view
    }()
    private lazy var interaction = UIFindInteraction(sessionDelegate: self)
    private weak var finder: EngineSessionFindInPage?

    var isVisible: Bool { interaction.isFindNavigatorVisible }

    func show(in view: UIView, finder: EngineSessionFindInPage, searchText: String?) {
        if anchor.superview !== view {
            anchor.frame = view.bounds
            view.addSubview(anchor)
            anchor.addInteraction(interaction)
        }
        self.finder = finder
        interaction.searchText = searchText ?? ""
        interaction.presentFindNavigator(showingReplace: false)
    }

    func hide() {
        interaction.dismissFindNavigator()
    }

    func findInteraction(_ interaction: UIFindInteraction, sessionFor view: UIView) -> UIFindSession? {
        guard let finder else { return nil }
        return GeckoFindSession(finder: finder, interaction: interaction)
    }

    func findInteraction(_ interaction: UIFindInteraction, didEnd session: UIFindSession) {
        finder?.clearFindMatches()
    }
}

/// One find session: asks the engine for matches and reports "n of m" to the find bar.
@available(iOS 16.0, *)
@MainActor
final class GeckoFindSession: UIFindSession {
    private weak var finder: EngineSessionFindInPage?
    private weak var interaction: UIFindInteraction?
    private var query = ""
    private var matchCount = 0
    private var matchIndex = NSNotFound
    private var searchTask: Task<Void, Never>?

    init(finder: EngineSessionFindInPage, interaction: UIFindInteraction?) {
        self.finder = finder
        self.interaction = interaction
        super.init()
    }

    override var resultCount: Int { matchCount }
    override var highlightedResultIndex: Int { matchIndex }
    override var supportsReplacement: Bool { false }

    override func performSearch(query: String, options: UITextSearchOptions?) {
        guard query != self.query || matchCount < 1 else { return }
        self.query = query
        search(backwards: false, after: .milliseconds(200))
    }

    override func highlightNextResult(in direction: UITextStorageDirection) {
        search(backwards: direction == .backward)
    }

    override func invalidateFoundResults() {
        searchTask?.cancel()
        finder?.clearFindMatches()
        apply(.notFound)
    }

    /// `delay` lets typing settle: Gecko drops the match count of a search a newer one overtakes.
    private func search(backwards: Bool, after delay: Duration = .zero) {
        searchTask?.cancel()
        guard !query.isEmpty, let finder else {
            invalidateFoundResults()
            return
        }
        let query = self.query
        searchTask = Task { [weak self] in
            if delay > .zero {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
            }
            let result = await finder.find(query, backwards: backwards)
            guard let self, !Task.isCancelled, query == self.query else { return }
            self.apply(result)
        }
    }

    private func apply(_ result: EngineFindResult) {
        matchCount = result.found ? max(result.total, 0) : 0
        matchIndex = result.found && result.current > 0 ? result.current - 1 : NSNotFound
        interaction?.updateResultCount()
    }
}
#endif
