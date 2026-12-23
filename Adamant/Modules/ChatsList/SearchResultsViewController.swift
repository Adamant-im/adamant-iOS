//
//  SearchResultsViewController.swift
//  Adamant
//
//  Created by Anton Boyarkin on 13/12/2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import CommonKit
import MarkdownKit
import Swinject
import UIKit

extension String.adamant {
    enum search {
        static var contacts: String {
            String.localized("SearchPage.Contacts", comment: "SearchPage: Contacts header")
        }
        static var messages: String {
            String.localized("SearchPage.Messages", comment: "SearchPage: Messages header")
        }
        static var newContactHeader: String {
            String.localized("SearchPage.Contact.New", comment: "SearchPage: Contacts header")
        }
        static var newContact: String {
            String.localized("SearchPage.Contact.Add.New", comment: "SearchPage: Contact new header")
        }
    }
}

@MainActor
protocol SearchResultDelegate: AnyObject {
    func didSelected(_ message: MessageTransaction)
    func didSelected(_ chatroom: Chatroom)
    func didSelected(_ account: CoreDataAccount)
}

final class SearchResultsViewController: UITableViewController {

    // MARK: - Dependencies
    let screensFactory: ScreensFactory
    let avatarService: AvatarService
    let addressBookService: AddressBookService
    let accountsProvider: AccountsProvider

    // MARK: Properties
    private var contacts: [Chatroom] = [Chatroom]()
    private var messages: [MessageTransaction] = [MessageTransaction]()
    private var searchText: String = ""
    private var newAccount: CoreDataAccount?

    private let markdownParser = MarkdownParser.forMessages(
        font: UIFont.systemFont(ofSize: ChatTableViewCell.shortDescriptionTextSize)
    )

    weak var delegate: SearchResultDelegate?

    // MARK: Init

    init(
        screensFactory: ScreensFactory,
        avatarService: AvatarService,
        addressBookService: AddressBookService,
        accountsProvider: AccountsProvider
    ) {
        self.screensFactory = screensFactory
        self.avatarService = avatarService
        self.addressBookService = addressBookService
        self.accountsProvider = accountsProvider
        super.init(nibName: String(describing: Self.self), bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        tableView.register(UINib(nibName: "ChatTableViewCell", bundle: nil), forCellReuseIdentifier: "resultCell")
        setColors()
    }

    // MARK: - Other

    func setColors() {
        view.backgroundColor = UIColor.adamant.backgroundColor
    }

    func updateResult(contacts: [Chatroom]?, messages: [MessageTransaction]?, searchText: String) {
        self.contacts = contacts ?? [Chatroom]()
        self.messages = messages ?? [MessageTransaction]()
        self.searchText = searchText
        self.newAccount = nil

        findAccountIfNeeded()

        tableView.reloadData()
    }

    // MARK: - Table view data source

    override func numberOfSections(in tableView: UITableView) -> Int {
        var sections: Int = 0
        if self.contacts.count > 0 {
            sections += 1
        }
        if self.messages.count > 0 {
            sections += 1
        }
        if newAccount != nil {
            sections += 1
        }
        return sections
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch defineSection(for: section) {
        case .contacts: return contacts.count
        case .messages: return messages.count
        case .new: return 1
        case .none: return 0
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "resultCell", for: indexPath) as! ChatTableViewCell

        switch defineSection(for: indexPath) {
        case .contacts:
            let contact = contacts[indexPath.row]
            cell.lastMessageLabel.textColor = UIColor.adamant.primary
            configureCell(cell, for: contact)

        case .messages:
            let message = messages[indexPath.row]
            cell.lastMessageLabel.textColor = nil  // Managed by NSAttributedText
            configureCell(cell, for: message)

        case .new:
            configureCell(cell, for: newAccount)

        case .none:
            break
        }

        return cell
    }

    private func configureCell(_ cell: ChatTableViewCell, for chatroom: Chatroom) {
        if let partner = chatroom.partner {
            cell.lastMessageLabel.text = partner.address
            cell.avatarImageView.tintColor = UIColor.adamant.primary
            cell.avatarImageView.roundingMode = .round
            cell.avatarImageView.clipsToBounds = true
            cell.borderWidth = 0

            if let avatarName = partner.avatar, let avatar = UIImage.asset(named: avatarName) {
                cell.avatarImage = avatar
            } else if let publicKey = partner.publicKey {
                let image = avatarService.avatar(for: publicKey, size: 200)
                cell.avatarImage = image
            } else {
                cell.avatarImage = nil
            }
        } else if let title = chatroom.title {
            cell.lastMessageLabel.text = title
        }

        cell.accountLabel.text = chatroom.getName(
            addressBookService: addressBookService
        )

        cell.hasUnreadMessages = false
        cell.dateLabel.text = nil
    }

    private func configureCell(_ cell: ChatTableViewCell, for message: MessageTransaction) {
        if let partner = message.chatroom?.partner {
            if let avatarName = partner.avatar, let avatar = UIImage.asset(named: avatarName) {
                cell.avatarImage = avatar
                cell.avatarImageView.tintColor = UIColor.adamant.primary
            } else {
                if let address = partner.publicKey {
                    let image = self.avatarService.avatar(for: address, size: 200)

                    cell.avatarImage = image
                    cell.avatarImageView.roundingMode = .round
                    cell.avatarImageView.clipsToBounds = true
                } else {
                    cell.avatarImage = nil
                }
                cell.borderWidth = 0
            }
        }

        cell.accountLabel.text = message.chatroom?.getName(
            addressBookService: addressBookService
        )

        cell.hasUnreadMessages = false

        cell.lastMessageLabel.attributedText = shortDescription(for: message)

        if let date = message.dateValue, date != .adamantNullDate {
            cell.dateLabel.text = date.humanizedDay(useTimeFormat: false)
        } else {
            cell.dateLabel.text = nil
        }
    }

    private func configureCell(_ cell: ChatTableViewCell, for partner: CoreDataAccount?) {
        guard let partner = partner else { return }

        if let avatarName = partner.avatar, let avatar = UIImage.asset(named: avatarName) {
            cell.avatarImage = avatar
            cell.avatarImageView.tintColor = UIColor.adamant.primary
        } else {
            if let address = partner.publicKey {
                let image = self.avatarService.avatar(for: address, size: 200)

                cell.avatarImage = image
                cell.avatarImageView.roundingMode = .round
                cell.avatarImageView.clipsToBounds = true
            } else {
                cell.avatarImage = nil
            }
            cell.borderWidth = 0
        }

        cell.lastMessageLabel.text = partner.address
        cell.accountLabel.text = .adamant.search.newContact
        cell.hasUnreadMessages = false
        cell.dateLabel.text = nil
    }

    /// The found text may be far from the beginning of a long message
    private func makeSnippet(_ text: String) -> String {
        guard
            let found = text.range(of: searchText, options: .caseInsensitive),
            let start = text.index(found.lowerBound, offsetBy: -snippetOffset, limitedBy: text.startIndex),
            start > text.startIndex
        else { return text }

        return "…" + text[start...]
    }

    private func shortDescription(for transaction: ChatTransaction) -> NSAttributedString? {
        switch transaction {
        case let message as MessageTransaction:
            guard let text = message.message.map(makeSnippet) else {
                return nil
            }

            let raw: String
            if message.isOutgoing {
                raw = "\(String.adamant.chatList.sentMessagePrefix)\(text)"
            } else {
                raw = text
            }

            let attributedString = markdownParser.parsePreview(raw)
            attributedString.addAttribute(
                .foregroundColor,
                value: UIColor.adamant.primary,
                range: NSRange(location: 0, length: attributedString.length)
            )

            if let ranges = attributedString.string.range(of: searchText, options: .caseInsensitive) {
                attributedString.addAttribute(
                    .foregroundColor,
                    value: UIColor.adamant.active,
                    range: NSRange(ranges, in: attributedString.string)
                )
            }

            return attributedString

        default:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let delegate = delegate else {
            return
        }

        switch defineSection(for: indexPath) {
        case .contacts:
            let contact = contacts[indexPath.row]
            delegate.didSelected(contact)

        case .messages:
            let message = messages[indexPath.row]
            delegate.didSelected(message)

        case .new:
            guard let account = newAccount else { return }
            delegate.didSelected(account)

        case .none:
            return
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch defineSection(for: section) {
        case .contacts: return String.adamant.search.contacts
        case .messages: return String.adamant.search.messages
        case .new: return String.adamant.search.newContactHeader
        case .none: return nil
        }
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        switch defineSection(for: indexPath) {
        case .contacts, .new, .none: return 60
        case .messages: return 80
        }
    }

    // MARK: - Working with sections
    private enum Section {
        case contacts
        case messages
        case none
        case new
    }

    private func defineSection(for indexPath: IndexPath) -> Section {
        return defineSection(for: indexPath.section)
    }

    private func defineSection(for section: Int) -> Section {
        if self.contacts.count > 0, self.messages.count > 0 {
            if section == 0 {
                return .contacts
            } else {
                return .messages
            }
        } else if self.contacts.count > 0 {
            return .contacts
        } else if self.messages.count > 0 {
            return .messages
        } else if newAccount != nil {
            return .new
        } else {
            return .none
        }
    }

    // MARK: Other

    @MainActor private func findAccountIfNeeded() {
        guard case .valid = AdamantUtilities.validateAdamantAddress(address: searchText),
            contacts.count == 0,
            messages.count == 0
        else { return }

        Task {
            guard let account = try? await accountsProvider.getAccount(byAddress: searchText) else { return }
            newAccount = account

            tableView.reloadData()
        }
    }
}

private let snippetOffset = 40
