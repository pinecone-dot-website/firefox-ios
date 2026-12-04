// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import GeckoView
import UIKit
import WebEngine

struct GeckoHistoryItem: EngineSessionBackForwardListItem {
    let url: URL
    let title: String?
}

/// `EngineSession` wrapping one `GeckoSession`.
///
/// Gecko's iOS embedding doesn't expose the back/forward list, find in page, zoom or
/// tracking protection yet, so those requirements are no-ops for now.
final class GeckoEngineSession: NSObject, EngineSession {
    weak var delegate: EngineSessionDelegate?
    nonisolated(unsafe) weak var telemetryProxy: EngineTelemetryProxy?

    let geckoSession: GeckoSession
    private var currentURL: URL?
    private var currentTitle: String?
    private var canGoBack = false
    private var canGoForward = false
    /// Gecko drops loads sent before a freshly opened window reports its first location,
    /// so earlier loads wait here.
    private var isWindowReady = false
    private var pendingLoad: String?

    /// Schemes Gecko loads itself. Anything else goes to `UIApplication.open`.
    static let webSchemes: Set<String> = ["http", "https", "about", "data", "blob", "file"]

    var isActive = false {
        didSet {
            guard isActive != oldValue, geckoSession.isOpen() else { return }
            geckoSession.setActive(isActive)
        }
    }

    init(geckoSession: GeckoSession = GeckoSession()) {
        self.geckoSession = geckoSession
        super.init()
        geckoSession.contentDelegate = self
        geckoSession.navigationDelegate = self
        geckoSession.progressDelegate = self
        geckoSession.promptDelegate = self
        geckoSession.open()
    }

    func load(browserURL: BrowserURL) {
        let url = browserURL.engineURL.absoluteString
        guard isWindowReady else {
            pendingLoad = url
            return
        }
        geckoSession.load(url)
    }

    func stopLoading() {
        geckoSession.stop()
    }

    func reload(bypassCache: Bool) {
        geckoSession.reload()
    }

    func goBack() {
        geckoSession.goBack()
    }

    func goForward() {
        geckoSession.goForward()
    }

    func scrollToTop() {}

    func showFindInPage(withSearchText searchText: String?) {}

    func goToHistory(item: EngineSessionBackForwardListItem) {}

    func currentHistoryItem() -> EngineSessionBackForwardListItem? {
        guard let currentURL else { return nil }
        return GeckoHistoryItem(url: currentURL, title: currentTitle)
    }

    func getBackListItems() -> [EngineSessionBackForwardListItem] {
        return []
    }

    func getForwardListItems() -> [EngineSessionBackForwardListItem] {
        return []
    }

    func restore(state: Data) {}

    func close() {
        geckoSession.contentDelegate = nil
        geckoSession.navigationDelegate = nil
        geckoSession.progressDelegate = nil
        geckoSession.promptDelegate = nil
        geckoSession.close()
    }

    func switchToStandardTrackingProtection() {}

    func switchToStrictTrackingProtection() {}

    func disableTrackingProtection() {}

    func toggleNoImageMode() {}

    func updatePageZoom(_ change: ZoomChangeValue) {}
}

extension GeckoEngineSession: NavigationDelegate {
    func onLocationChange(session: GeckoSession, url: String?, permissions: [ContentPermission]) {
        if !isWindowReady {
            isWindowReady = true
            if let pendingLoad {
                self.pendingLoad = nil
                geckoSession.load(pendingLoad)
                return
            }
        }
        guard let url else { return }
        currentURL = URL(string: url)
        delegate?.onLocationChange(url: url)
    }

    func onCanGoBack(session: GeckoSession, canGoBack: Bool) {
        self.canGoBack = canGoBack
        delegate?.onNavigationStateChange(canGoBack: canGoBack, canGoForward: canGoForward)
    }

    func onCanGoForward(session: GeckoSession, canGoForward: Bool) {
        self.canGoForward = canGoForward
        delegate?.onNavigationStateChange(canGoBack: canGoBack, canGoForward: canGoForward)
    }

    func onLoadRequest(session: GeckoSession, request: LoadRequest) async -> AllowOrDeny {
        guard let url = URL(string: request.uri) else { return .deny }
        guard GeckoEngineSession.webSchemes.contains(url.scheme?.lowercased() ?? "") else {
            if request.hasUserGesture {
                await UIApplication.shared.open(url)
            }
            return .deny
        }
        if request.target == .new, let newTabDelegate = delegate as? EngineSessionNewTabDelegate {
            newTabDelegate.onRequestOpenNewTab(url: url)
            return .deny
        }
        return .allow
    }

    func onSubframeLoadRequest(session: GeckoSession, request: LoadRequest) async -> AllowOrDeny {
        return .allow
    }

    // Gecko's iOS handler can't accept a returned session yet (it asserts the session is
    // open, then opens it again), so new windows go through onLoadRequest's new-tab path.
    func onNewSession(session: GeckoSession, uri: String) async -> GeckoSession? {
        return nil
    }
}

extension GeckoEngineSession: ProgressDelegate {
    func onPageStart(session: GeckoSession, url: String) {
        delegate?.onLoadingStateChange(loading: true)
    }

    func onPageStop(session: GeckoSession, success: Bool) {
        delegate?.onLoadingStateChange(loading: false)
    }

    func onProgressChange(session: GeckoSession, progress: Int) {
        delegate?.onProgress(progress: Double(progress) / 100)
    }

    func onSecurityChange(session: GeckoSession, securityInfo: SecurityInformation) {
        delegate?.onHasOnlySecureContentChanged(secure: securityInfo.isSecure)
    }
}

extension GeckoEngineSession: ContentDelegate {
    func onTitleChange(session: GeckoSession, title: String) {
        currentTitle = title
        delegate?.onTitleChange(title: title)
    }

    func onPreviewImage(session: GeckoSession, previewImageUrl: String) {}

    func onFocusRequest(session: GeckoSession) {}

    func onCloseRequest(session: GeckoSession) {}

    func onFullScreen(session: GeckoSession, fullScreen: Bool) {}

    func onMetaViewportFitChange(session: GeckoSession, viewportFit: String) {}

    func onProductUrl(session: GeckoSession) {}

    func onContextMenu(session: GeckoSession, screenX: Int, screenY: Int, element: ContextElement) {
        guard let menuDelegate = delegate as? EngineSessionContextMenuDelegate,
              let contextElement = GeckoEngineSession.contextMenuElement(
                  element, screenPoint: CGPoint(x: screenX, y: screenY)
              )
        else { return }
        menuDelegate.onContextMenu(element: contextElement)
    }

    /// Nil when the press wasn't on a link or an image.
    static func contextMenuElement(_ element: ContextElement, screenPoint: CGPoint) -> EngineContextMenuElement? {
        let linkURL = element.linkUri.flatMap(URL.init(string:))
        let imageURL = element.type == .image ? element.srcUri.flatMap(URL.init(string:)) : nil
        guard linkURL != nil || imageURL != nil else { return nil }
        let title = [element.title, element.altText, element.textContent]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        return EngineContextMenuElement(linkURL: linkURL, imageURL: imageURL, title: title, screenPoint: screenPoint)
    }

    func onCrash(session: GeckoSession) {}

    func onKill(session: GeckoSession) {}

    func onFirstComposite(session: GeckoSession) {}

    func onFirstContentfulPaint(session: GeckoSession) {}

    func onPaintStatusReset(session: GeckoSession) {}

    func onWebAppManifest(session: GeckoSession, manifest: Any) {}

    func onSlowScript(session: GeckoSession, scriptFileName: String) async -> SlowScriptResponse {
        return .resume
    }

    func onShowDynamicToolbar(session: GeckoSession) {}
}

extension GeckoEngineSession: PromptDelegate {
    func onPrompt(session: GeckoSession, prompt: PromptRequest) async -> PromptResponse {
        guard let promptDelegate = delegate as? EngineSessionPromptDelegate else { return .dismiss }
        let response = await promptDelegate.onPrompt(GeckoEngineSession.enginePrompt(prompt))
        return GeckoEngineSession.promptResponse(response)
    }

    func onPromptDismiss(session: GeckoSession, promptId: String) {
        (delegate as? EngineSessionPromptDelegate)?.onPromptDismiss(id: promptId)
    }

    static func enginePrompt(_ prompt: PromptRequest) -> EnginePrompt {
        let kind: EnginePrompt.Kind
        switch prompt.kind {
        case .alert: kind = .alert
        case .button: kind = .confirm
        case .text: kind = .textInput
        case let .choice(multiple): kind = .choice(multiple: multiple)
        }
        return EnginePrompt(id: prompt.id,
                            kind: kind,
                            message: prompt.message,
                            defaultText: prompt.defaultText,
                            checkMessage: prompt.checkMessage,
                            acceptTitle: prompt.positiveButtonTitle,
                            declineTitle: prompt.negativeButtonTitle,
                            choices: prompt.choices.map(GeckoEngineSession.engineChoice))
    }

    static func promptResponse(_ response: EnginePromptResponse) -> PromptResponse {
        switch response {
        case .dismiss: return .dismiss
        case let .accept(text, checkValue): return .accept(text: text, checkValue: checkValue)
        case let .decline(checkValue): return .decline(checkValue: checkValue)
        case let .choose(ids): return .choose(ids)
        }
    }

    static func engineChoice(_ choice: PromptChoice) -> EnginePromptChoice {
        return EnginePromptChoice(id: choice.id,
                                  label: choice.label,
                                  disabled: choice.disabled,
                                  selected: choice.selected,
                                  isSeparator: choice.isSeparator,
                                  items: choice.items?.map(engineChoice))
    }
}

extension GeckoEngineSession: EngineSessionFindInPage {
    func find(_ text: String, backwards: Bool) async -> EngineFindResult {
        guard let result = try? await geckoSession.findInPage(text, backwards: backwards) else {
            return .notFound
        }
        // Gecko highlights only once a search exists.
        geckoSession.setFindHighlightAll(true)
        return EngineFindResult(found: result.found, current: result.current, total: result.total)
    }

    func clearFindMatches() {
        geckoSession.clearFindMatches()
    }
}
