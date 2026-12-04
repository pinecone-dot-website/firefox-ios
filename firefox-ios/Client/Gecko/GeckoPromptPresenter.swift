// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

#if GECKO_ENGINE
import Shared
import UIKit
import WebEngine

/// Shows a Gecko tab's page dialogs as alerts, like the WebKit build's `BrowserPrompts`, and a
/// `<select>`'s options as a picker sheet. Answers each exactly once: from the user, from the engine
/// dismissing it, or from `dismissAll`.
@MainActor
final class GeckoPromptPresenter {
    private final class Pending {
        let controller: UIViewController
        private var continuation: CheckedContinuation<EnginePromptResponse, Never>?

        init(controller: UIViewController, continuation: CheckedContinuation<EnginePromptResponse, Never>) {
            self.controller = controller
            self.continuation = continuation
        }

        func finish(_ response: EnginePromptResponse) {
            continuation?.resume(returning: response)
            continuation = nil
        }
    }

    private var pending: [String: Pending] = [:]

    var hasPrompt: Bool { !pending.isEmpty }

    func present(_ prompt: EnginePrompt,
                 title: String?,
                 from presenter: UIViewController) async -> EnginePromptResponse {
        let key = prompt.id.isEmpty ? UUID().uuidString : prompt.id
        let answer: @MainActor (EnginePromptResponse) -> Void = { [weak self] response in
            self?.finish(key, response)
        }
        let controller: UIViewController
        if case .choice = prompt.kind {
            controller = GeckoChoicePickerViewController(prompt: prompt, answer: answer).embeddedInSheet()
        } else {
            controller = GeckoPromptPresenter.alertController(for: prompt, title: title, answer: answer)
        }
        return await withCheckedContinuation { continuation in
            pending[key] = Pending(controller: controller, continuation: continuation)
            presenter.present(controller, animated: true)
        }
    }

    func dismiss(id: String) {
        guard let entry = pending.removeValue(forKey: id) else { return }
        entry.controller.presentingViewController?.dismiss(animated: true)
        entry.finish(.dismiss)
    }

    func dismissAll() {
        Array(pending.keys).forEach(dismiss(id:))
    }

    private func finish(_ key: String, _ response: EnginePromptResponse) {
        pending.removeValue(forKey: key)?.finish(response)
    }

    static func alertController(for prompt: EnginePrompt,
                                title: String?,
                                answer: @escaping @MainActor (EnginePromptResponse) -> Void) -> UIAlertController {
        let controller = UIAlertController(title: title, message: prompt.message, preferredStyle: .alert)
        let acceptTitle = prompt.acceptTitle ?? .OKString
        let declineTitle = prompt.declineTitle ?? .CancelString

        switch prompt.kind {
        case .alert:
            controller.addAction(UIAlertAction(title: acceptTitle, style: .default) { _ in
                answer(.accept())
            })
        case .confirm:
            controller.addAction(UIAlertAction(title: acceptTitle, style: .default) { _ in
                answer(.accept())
            })
            controller.addAction(UIAlertAction(title: declineTitle, style: .cancel) { _ in
                answer(.decline())
            })
        case .textInput:
            controller.addTextField { field in
                field.text = prompt.defaultText
            }
            controller.addAction(UIAlertAction(title: acceptTitle, style: .default) { [weak controller] _ in
                answer(.accept(text: controller?.textFields?.first?.text ?? ""))
            })
            controller.addAction(UIAlertAction(title: declineTitle, style: .cancel) { _ in
                answer(.decline())
            })
        case .choice:
            break
        }

        // Gecko offers this after repeated dialogs; picking it stops the page opening more.
        if let checkMessage = prompt.checkMessage {
            controller.addAction(UIAlertAction(title: checkMessage, style: .destructive) { _ in
                answer(prompt.kind == .alert ? .accept(checkValue: true) : .decline(checkValue: true))
            })
        }
        return controller
    }
}
#endif
