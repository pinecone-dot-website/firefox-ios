// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// A page dialog: `alert()`, `confirm()`, `prompt()`, or a `<select>`'s options.
public struct EnginePrompt: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case alert
        case confirm
        case textInput
        /// A `<select>`: pick one, or several when `multiple`.
        case choice(multiple: Bool)
    }

    /// Identifies the dialog in `onPromptDismiss`.
    public let id: String
    public let kind: Kind
    public let message: String?
    public let defaultText: String?
    /// A checkbox label the engine offers, such as "Prevent this page from creating additional
    /// dialogs".
    public let checkMessage: String?
    /// Custom labels for OK and Cancel, when the page or engine provides them.
    public let acceptTitle: String?
    public let declineTitle: String?
    /// The options, for `.choice`.
    public let choices: [EnginePromptChoice]

    public init(id: String,
                kind: Kind,
                message: String?,
                defaultText: String? = nil,
                checkMessage: String? = nil,
                acceptTitle: String? = nil,
                declineTitle: String? = nil,
                choices: [EnginePromptChoice] = []) {
        self.id = id
        self.kind = kind
        self.message = message
        self.defaultText = defaultText
        self.checkMessage = checkMessage
        self.acceptTitle = acceptTitle
        self.declineTitle = declineTitle
        self.choices = choices
    }
}

/// One `<option>`, an `<optgroup>` (with `items`), or a separator.
public struct EnginePromptChoice: Equatable, Sendable {
    public let id: String
    public let label: String
    public let disabled: Bool
    public let selected: Bool
    public let isSeparator: Bool
    /// The group's options, when this is an `<optgroup>`.
    public let items: [EnginePromptChoice]?

    public init(id: String,
                label: String,
                disabled: Bool = false,
                selected: Bool = false,
                isSeparator: Bool = false,
                items: [EnginePromptChoice]? = nil) {
        self.id = id
        self.label = label
        self.disabled = disabled
        self.selected = selected
        self.isSeparator = isSeparator
        self.items = items
    }
}

public enum EnginePromptResponse: Equatable, Sendable {
    /// The dialog went away unanswered.
    case dismiss
    /// OK. `text` is the entered value for `.textInput`.
    case accept(text: String? = nil, checkValue: Bool = false)
    /// Cancel.
    case decline(checkValue: Bool = false)
    /// The ids of the chosen options, for `.choice`.
    case choose([String])
}

/// Optional extra for an `EngineSessionDelegate`: a page opened a dialog. Engines whose views
/// raise dialogs through their own delegate (WebKit's `WKUIDelegate`) don't use this.
@MainActor
public protocol EngineSessionPromptDelegate: AnyObject {
    /// Show `prompt` and return the answer. The page waits until this returns.
    func onPrompt(_ prompt: EnginePrompt) async -> EnginePromptResponse

    /// The page no longer needs the dialog with this id. May arrive for dialogs already answered.
    func onPromptDismiss(id: String)
}
