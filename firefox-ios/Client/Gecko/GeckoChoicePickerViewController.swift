// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

#if GECKO_ENGINE
import Shared
import UIKit
import WebEngine

/// A `<select>`'s options in a sheet: optgroups become sections, chosen options get a checkmark.
/// A single choice answers on the first tap. A multiple choice toggles options and answers with
/// the chosen set on Done or when the sheet is swiped away.
@MainActor
final class GeckoChoicePickerViewController: UITableViewController, UIAdaptivePresentationControllerDelegate {
    struct Section: Equatable {
        let title: String?
        let rows: [EnginePromptChoice]
    }

    private static let cellID = "choice"

    let sections: [Section]
    let isMultiple: Bool
    private(set) var chosen: Set<String>
    private let answer: @MainActor (EnginePromptResponse) -> Void
    private var answered = false

    init(prompt: EnginePrompt, answer: @escaping @MainActor (EnginePromptResponse) -> Void) {
        if case let .choice(multiple) = prompt.kind {
            isMultiple = multiple
        } else {
            isMultiple = false
        }
        sections = GeckoChoicePickerViewController.sections(for: prompt.choices)
        chosen = Set(sections.flatMap(\.rows).filter(\.selected).map(\.id))
        self.answer = answer
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Wraps the picker in a navigation controller presented as a resizable sheet.
    func embeddedInSheet() -> UINavigationController {
        let navigation = UINavigationController(rootViewController: self)
        navigation.modalPresentationStyle = .pageSheet
        if let sheet = navigation.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        navigation.presentationController?.delegate = self
        return navigation
    }

    /// Top-level options go in untitled sections, split at separators; each optgroup is a section.
    static func sections(for choices: [EnginePromptChoice]) -> [Section] {
        var sections: [Section] = []
        var loose: [EnginePromptChoice] = []
        func flushLoose() {
            if !loose.isEmpty {
                sections.append(Section(title: nil, rows: loose))
                loose = []
            }
        }
        for choice in choices {
            if choice.isSeparator {
                flushLoose()
            } else if let items = choice.items {
                flushLoose()
                let rows = items.filter { !$0.isSeparator && $0.items == nil }
                sections.append(Section(title: choice.label, rows: rows))
            } else {
                loose.append(choice)
            }
        }
        flushLoose()
        return sections
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellID)
        if isMultiple {
            navigationItem.rightBarButtonItem = UIBarButtonItem(
                barButtonSystemItem: .done, target: self, action: #selector(doneTapped)
            )
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let first = firstChosenIndexPath() else { return }
        tableView.scrollToRow(at: first, at: .middle, animated: false)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].rows.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return sections[section].title
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellID, for: indexPath)
        let choice = sections[indexPath.section].rows[indexPath.row]
        var content = cell.defaultContentConfiguration()
        content.text = choice.label
        content.textProperties.color = choice.disabled ? .secondaryLabel : .label
        cell.contentConfiguration = content
        cell.accessoryType = chosen.contains(choice.id) ? .checkmark : .none
        cell.selectionStyle = choice.disabled ? .none : .default
        cell.accessibilityTraits = choice.disabled ? [.notEnabled] : []
        return cell
    }

    override func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        return !sections[indexPath.section].rows[indexPath.row].disabled
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let choice = sections[indexPath.section].rows[indexPath.row]
        guard !choice.disabled else { return }
        if isMultiple {
            if chosen.contains(choice.id) {
                chosen.remove(choice.id)
            } else {
                chosen.insert(choice.id)
            }
            tableView.reloadRows(at: [indexPath], with: .none)
        } else {
            chosen = [choice.id]
            finish(.choose([choice.id]))
            dismiss(animated: true)
        }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        finish(isMultiple ? .choose(chosenInOrder()) : .dismiss)
    }

    @objc
    private func doneTapped() {
        finish(.choose(chosenInOrder()))
        dismiss(animated: true)
    }

    private func finish(_ response: EnginePromptResponse) {
        guard !answered else { return }
        answered = true
        answer(response)
    }

    private func chosenInOrder() -> [String] {
        return sections.flatMap(\.rows).map(\.id).filter(chosen.contains)
    }

    private func firstChosenIndexPath() -> IndexPath? {
        for (section, rows) in sections.map(\.rows).enumerated() {
            if let row = rows.firstIndex(where: { chosen.contains($0.id) }) {
                return IndexPath(row: row, section: section)
            }
        }
        return nil
    }
}

#endif
