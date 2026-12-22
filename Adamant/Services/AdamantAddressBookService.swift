//
//  AdamantAddressBookService.swift
//  Adamant
//
//  Created by Anton Boyarkin on 24/07/2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import Combine
import CommonKit
import UIKit

@MainActor
final class AdamantAddressBookService: AddressBookService {
    let addressBookKey = "contact_list"
    let waitTime: TimeInterval = 20.0  // in sec
    private let confirmationInterval: TimeInterval = 3
    private let maxConfirmationChecks = 20

    private struct Owner {
        let address: String
        let balance: Decimal
        let keypair: Keypair
    }

    private var currentOwner: Owner? {
        guard let account = accountService.account, let keypair = accountService.keypair else { return nil }
        return .init(address: account.address, balance: account.balance, keypair: keypair)
    }

    // MARK: - Dependencies

    private let apiService: AdamantApiServiceProtocol
    private let adamantCore: AdamantCore
    private let accountService: AccountService
    private let dialogService: DialogService

    // MARK: - Properties

    var addressBook: [String: String] = [:]

    private(set) var hasChanges = false

    private var removedNames = [String: String]()

    /// Whose contacts are not saved yet. The account service forgets the account before it tells about the logout
    private var unsavedOwner: Owner?
    private var savingBook: [String: String]?

    private var savingBookTaskId = UIBackgroundTaskIdentifier.invalid
    private var savingBookOnLogoutTaskId = UIBackgroundTaskIdentifier.invalid

    private var notificationsSet: Set<AnyCancellable> = []

    // MARK: - Lifecycle
    init(
        apiService: AdamantApiServiceProtocol,
        adamantCore: AdamantCore,
        accountService: AccountService,
        dialogService: DialogService
    ) {
        self.apiService = apiService
        self.adamantCore = adamantCore
        self.accountService = accountService
        self.dialogService = dialogService
        addObservers()
    }

    // MARK: Observers

    private func addObservers() {
        // Update on login

        NotificationCenter.default
            .notifications(named: .AdamantAccountService.userLoggedIn)
            .sink { [weak self] _ in
                Task { [weak self] in
                    _ = await self?.update()
                }
            }
            .store(in: &notificationsSet)

        // Save and clean on logout

        NotificationCenter.default
            .notifications(named: .AdamantAccountService.userLoggedOut)
            .sink { [weak self] _ in
                Task { [weak self] in
                    _ = await self?.userLoggedOut()
                }
            }
            .store(in: &notificationsSet)
    }

    // MARK: - Observer Actions

    private func userLoggedOut() async {
        let book = addressBook
        let owner = hasChanges && savingBook != book ? unsavedOwner : nil

        hasChanges = false
        unsavedOwner = nil
        addressBook.removeAll()
        removedNames.removeAll()

        guard let owner else { return }

        savingBookOnLogoutTaskId = UIApplication.shared.beginBackgroundTask { [weak self] in
            self?.endSavingOnLogout()
        }

        _ = try? await saveAddressBook(book, owner: owner)
        endSavingOnLogout()
    }

    private func endSavingOnLogout() {
        guard savingBookOnLogoutTaskId != .invalid else { return }
        UIApplication.shared.endBackgroundTask(savingBookOnLogoutTaskId)
        savingBookOnLogoutTaskId = .invalid
    }

    // MARK: - Setting

    @MainActor func getName(for key: String) -> String? {
        return addressBook[key]?.checkAndReplaceSystemWallets()
    }

    @MainActor func getName(for partner: BaseAccount?) -> String? {
        guard let partenerAddress = partner?.address else {
            return nil
        }

        return getName(for: partenerAddress) ?? partner?.name?.checkAndReplaceSystemWallets()
    }

    func set(name: String, for address: String) async {
        guard addressBook[address] == nil || addressBook[address] != name else {
            return
        }

        let changes: [AddressBookChange]

        if name.count > 0 {
            if let prevName = addressBook[address] {
                if prevName == name {
                    return
                }

                changes = [AddressBookChange.updated(address: address, name: name)]
            } else {
                changes = [AddressBookChange.newName(address: address, name: name)]
            }

            addressBook[address] = name
        } else if let prevName = addressBook[address] {
            addressBook.removeValue(forKey: address)
            removedNames[address] = prevName
            changes = [AddressBookChange.removed(address: address)]
        } else {
            return
        }

        hasChanges = true
        unsavedOwner = currentOwner

        NotificationCenter.default.post(
            name: Notification.Name.AdamantAddressBookService.addressBookUpdated,
            object: self,
            userInfo: [AdamantUserInfoKey.AddressBook.changes: changes]
        )

        try? await Task.sleep(interval: waitTime)
        await saveIfNeeded()
    }

    // MARK: - Updating

    func update() async -> AddressBookServiceResult? {
        guard !hasChanges else {
            return nil
        }

        do {
            let book = try await getAddressBook()

            guard self.addressBook != book else {
                return .success
            }

            var localBook = self.addressBook
            var changes = [AddressBookChange]()

            for (address, name) in book {
                if let localName = localBook[address] {
                    if localName != name {
                        localBook[address] = name
                        changes.append(AddressBookChange.updated(address: address, name: name))
                    }
                } else {
                    if let removedName = self.removedNames[address], removedName == name {
                        continue
                    }

                    localBook[address] = name
                    changes.append(AddressBookChange.newName(address: address, name: name))
                }
            }

            self.addressBook = localBook

            NotificationCenter.default.post(
                name: Notification.Name.AdamantAddressBookService.addressBookUpdated,
                object: self,
                userInfo: [AdamantUserInfoKey.AddressBook.changes: changes]
            )

            return .success
        } catch {
            return nil
        }
    }

    // MARK: - Saving

    func saveIfNeeded() async {
        guard savingBook == nil else { return }

        savingBookTaskId = UIApplication.shared.beginBackgroundTask { [weak self] in
            self?.endSaving()
        }

        // Contacts can be changed while the previous version is being saved
        while hasChanges, let owner = currentOwner {
            let book = addressBook
            let removedNames = removedNames
            savingBook = book

            guard
                let id = try? await saveAddressBook(book, owner: owner),
                await isConfirmed(transactionId: id),
                currentOwner?.address == owner.address
            else { break }

            hasChanges = addressBook != book
            self.removedNames = self.removedNames.filter { removedNames[$0.key] != $0.value }
        }

        savingBook = nil
        endSaving()
    }

    private func endSaving() {
        guard savingBookTaskId != .invalid else { return }
        UIApplication.shared.endBackgroundTask(savingBookTaskId)
        savingBookTaskId = .invalid
    }

    /// Holds updates until the transaction is on the backend
    private func isConfirmed(transactionId: UInt64) async -> Bool {
        for _ in 0..<maxConfirmationChecks {
            try? await Task.sleep(interval: confirmationInterval)
            if case .success = await apiService.getTransaction(id: transactionId) { return true }
        }

        return false
    }

    private func saveAddressBook(_ book: [String: String], owner: Owner) async throws -> UInt64 {
        guard owner.balance >= AdamantApiService.KvsFee else {
            throw AddressBookServiceError.notEnoughMoney
        }

        // MARK: 1. Pack and ecode address book

        let packed = AdamantAddressBookService.packAddressBook(book: book)

        guard
            let encodeResult = adamantCore.encodeValue(
                packed,
                privateKey: owner.keypair.privateKey
            )
        else {
            throw AddressBookServiceError.internalError(message: "Processing error", error: nil)
        }

        let value = AdamantUtilities.JSONStringify(
            value: [
                "message": encodeResult.message,
                "nonce": encodeResult.nonce
            ] as AnyObject
        )

        // MARK: 2. Submit to KVS

        do {
            let id = try await apiService.store(
                .init(
                    key: addressBookKey,
                    value: value,
                    keypair: owner.keypair
                ),
                date: AdmWalletService.correctedDate
            ).get()

            return id
        } catch let error {
            throw AddressBookServiceError.apiServiceError(error: error)
        }
    }

    // MARK: - Getting address book

    private func getAddressBook() async throws -> [String: String] {
        guard let loggedAccount = accountService.account,
            let keypair = accountService.keypair
        else {
            throw AddressBookServiceError.notLogged
        }

        let address = loggedAccount.address

        do {
            let rawValue = try await apiService.get(key: addressBookKey, sender: address).get()
            guard let value = rawValue,
                let object = value.toDictionary(),
                let message = object["message"] as? String,
                let nonce = object["nonce"] as? String
            else {
                throw AddressBookServiceError.internalError(message: "Processing error", error: nil)
            }

            // MARK: Encoding

            guard
                let result = adamantCore.decodeValue(
                    rawMessage: message,
                    rawNonce: nonce,
                    privateKey: keypair.privateKey
                ),
                let value = result.matches(for: "\\{.*\\}").first,
                let object = value.toDictionary(),
                let rawAddressBook = object["payload"] as? [String: Any]
            else {
                throw AddressBookServiceError.internalError(message: "Encoding error", error: nil)
            }

            let book = AdamantAddressBookService.processAddressBook(rawBook: rawAddressBook)

            return book
        } catch let error as ApiServiceError {
            throw AddressBookServiceError.apiServiceError(error: error)
        } catch {
            throw AddressBookServiceError.internalError(
                message: error.localizedDescription,
                error: error
            )
        }
    }
}

// MARK: - Tools

extension AdamantAddressBookService {
    private static func processAddressBook(rawBook: [String: Any]) -> [String: String] {
        var processedBook = [String: String]()
        for key in rawBook.keys {
            if let value = rawBook[key] as? [String: Any], let displayName = value["displayName"] as? String {
                if !displayName.trimmingCharacters(in: .whitespaces).isEmpty {
                    processedBook[key] = displayName
                }
            }
        }
        return processedBook
    }

    private static func packAddressBook(book: [String: String]) -> [String: Any] {
        var processedBook = [String: Any]()
        for key in book.keys {
            if let value = book[key] {
                processedBook[key] = ["displayName": value]
            }
        }
        return processedBook
    }
}
