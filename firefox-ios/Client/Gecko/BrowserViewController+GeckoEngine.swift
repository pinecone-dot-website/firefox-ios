// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

#if GECKO_ENGINE
import Foundation
import Shared
import UIKit
import WebEngine

extension BrowserViewController {
    func observeEngine(of tab: Tab) {
        GeckoDownloads.shared.windowUUID = windowUUID
        GeckoDownloads.shared.attach(to: GeckoBridge.engine)
        tab.engine?.onEvent = { [weak self, weak tab] event in
            guard let self, let tab else { return }
            self.handleEngineEvent(event, tab: tab)
        }
        tab.engine?.onOpenNewTab = { [weak self, weak tab] url in
            guard let self, let tab else { return }
            self.addTab(rURL: url, isPrivate: false, currentTab: tab)
        }
        tab.engine?.onShowContextMenu = { [weak self, weak tab] element in
            guard let self, let tab else { return }
            self.presentEngineContextMenu(element, tab: tab)
        }
        tab.engine?.onPrompt = { [weak self, weak tab] prompt in
            guard let self, let tab else { return .dismiss }
            return await self.presentEnginePrompt(prompt, tab: tab)
        }
    }

    /// A page dialog for `tab`. Dialogs from background tabs are dismissed; the WebKit build queues them.
    func presentEnginePrompt(_ prompt: EnginePrompt, tab: Tab) async -> EnginePromptResponse {
        guard tab === tabManager.selectedTab, let engine = tab.engine else { return .dismiss }
        var presenter: UIViewController = self
        while let presented = presenter.presentedViewController, !presented.isBeingDismissed {
            presenter = presented
        }
        return await engine.promptPresenter.present(prompt,
                                                    title: Self.enginePromptTitle(for: tab.url),
                                                    from: presenter)
    }

    /// The page origin, as the WebKit build titles its dialogs.
    static func enginePromptTitle(for url: URL?) -> String? {
        guard let url, let scheme = url.scheme, let host = url.host else { return nil }
        guard let port = url.port else { return "\(scheme)://\(host)" }
        return "\(scheme)://\(host):\(port)"
    }

    /// Fennec's WebKit long-press menu (`createActions`), shown where Gecko saw the press.
    func presentEngineContextMenu(_ element: EngineContextMenuElement, tab: Tab) {
        guard tab === tabManager.selectedTab,
              let engine = tab.engine,
              let webView = tab.webView,
              let url = element.linkURL ?? element.imageURL,
              let screen = engine.view.window?.windowScene?.screen
        else { return }

        let actions = createActions(isPrivate: tab.isPrivate,
                                    url: url,
                                    addTab: addTab,
                                    title: element.title,
                                    image: element.imageURL,
                                    currentTab: tab,
                                    webView: webView)
        let menu = UIMenu(title: url.normalizedHostWithLRI ?? url.absoluteString, children: actions)
        let point = engine.view.convert(element.screenPoint, from: screen.coordinateSpace)
        engine.contextMenuPresenter.present(menu, at: point, in: engine.view)
    }

    /// The parts of `webView(_:didCommit:)` that don't depend on WebKit scripts. Gecko reports a
    /// location on commit and on same-document changes, so both land here.
    func handleEngineLocationChange(url: URL, tab: Tab) {
        tab.url = url
        navigateInTab(tab: tab, webViewStatus: .url)
        guard tab === tabManager.selectedTab else { return }
        updateUIForReaderHomeStateForTab(tab, focusUrlBar: true)
        updateInContentHomePanel(tab.url, focusUrlBar: true)
    }

    /// `handleHasOnlySecureContentChanged(webView:)` without its `webView.url` check: a Gecko
    /// tab's `WKWebView` never loads, so its URL is always nil.
    func handleEngineSecureContentChanged(_ secure: Bool, tab: Tab) {
        guard tab === tabManager.selectedTab else { return }
        store.dispatch(
            TrackingProtectionAction(windowUUID: windowUUID,
                                     actionType: TrackingProtectionActionType.updateConnectionStatus)
        )
        let isWebsiteMode = tab.url?.isReaderModeURL == false
        store.dispatch(
            ToolbarModernAction.lockIconChanged(hasOnlySecureContent: secure, isWebsiteMode: isWebsiteMode),
            forWindowUUID: windowUUID
        )
    }

    /// The parts of `webView(_:didFinish:)` that don't depend on WebKit.
    func handleEngineLoadFinished(tab: Tab) {
        guard let url = tab.url, InternalURL(url) == nil else { return }
        if let title = tab.title, tab === tabManager.selectedTab {
            tab.lastTitle = title
            tabManager.notifyCurrentTabDidFinishLoading()
        }
        tabManager.commitChanges()
        navigateInTab(tab: tab, webViewStatus: .finishedNavigation)
    }
}
#endif
