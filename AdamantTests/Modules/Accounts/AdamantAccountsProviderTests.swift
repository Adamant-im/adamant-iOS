//
//  AdamantAccountsProviderTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import CoreData
import XCTest

@testable import Adamant

@MainActor
final class AdamantAccountsProviderTests: XCTestCase {
    private var stack: InMemoryCoreDataStack!
    private var apiService: AdamantApiServiceProtocolMock!
    private var sut: AdamantAccountsProvider!

    override func setUp() async throws {
        try await super.setUp()
        stack = try InMemoryCoreDataStack(modelUrl: AdamantResources.coreDataModel)
        apiService = AdamantApiServiceProtocolMock()
        sut = AdamantAccountsProvider(
            stack: stack,
            apiService: apiService,
            addressBookService: AddressBookServiceStub()
        )
    }

    override func tearDown() async throws {
        sut = nil
        apiService = nil
        stack = nil
        try await super.tearDown()
    }

    func test_getAccount_savesVerifiedKeyFromNode() async throws {
        givenNodeReturns(publicKey: Constants.publicKey)

        let account = try await sut.getAccount(byAddress: Constants.address)

        XCTAssertEqual(account.publicKey, Constants.publicKey)
        XCTAssertFalse(account.isDummy)
    }

    func test_getAccount_rejectsStrangerKeyFromNode() async {
        givenNodeReturns(publicKey: Constants.strangerPublicKey)

        await assertInvalidPublicKey { try await self.sut.getAccount(byAddress: Constants.address) }
        XCTAssertEqual(savedAccounts().count, 0)
    }

    func test_getAccount_rejectsMalformedKeyFromNode() async {
        givenNodeReturns(publicKey: String(Constants.publicKey.dropLast(2)))

        await assertInvalidPublicKey { try await self.sut.getAccount(byAddress: Constants.address) }
    }

    func test_getAccount_marksAccountWithoutKeyAsDummy() async throws {
        givenNodeReturns(publicKey: nil)

        let account = try await sut.getAccount(byAddress: Constants.address)

        XCTAssertTrue(account.isDummy)
    }

    func test_getAccount_returnsCachedAccountWithoutRequest() async throws {
        saveAccount(publicKey: Constants.publicKey)

        let account = try await sut.getAccount(byAddress: Constants.address)

        XCTAssertEqual(account.publicKey, Constants.publicKey)
        apiService.verify(.getAccount(byAddress: .any), count: 0)
    }

    func test_getAccount_repairsWrongKeySavedByOlderVersion() async throws {
        saveAccount(publicKey: Constants.strangerPublicKey)
        givenNodeReturns(publicKey: Constants.publicKey)

        let account = try await sut.getAccount(byAddress: Constants.address)

        XCTAssertEqual(account.publicKey, Constants.publicKey)
        XCTAssertEqual(savedAccounts().compactMap(\.publicKey), [Constants.publicKey])
    }

    func test_getAccountWithKey_usesVerifiedKeyWithoutRequest() async throws {
        let account = try await sut.getAccount(byAddress: Constants.address, publicKey: Constants.publicKey)

        XCTAssertEqual(account.publicKey, Constants.publicKey)
        apiService.verify(.getAccount(byAddress: .any), count: 0)
    }

    func test_getAccountWithKey_ignoresStrangerKeyFromTransaction() async throws {
        givenNodeReturns(publicKey: Constants.publicKey)

        let account = try await sut.getAccount(byAddress: Constants.address, publicKey: Constants.strangerPublicKey)

        XCTAssertEqual(account.publicKey, Constants.publicKey)
    }

    func test_getAccount_systemChatIsNotDuplicated() async throws {
        let address = try XCTUnwrap(
            AdamantContacts.systemAddresses.first { AdamantUtilities.validateAdamantAddress(address: $0) == .system }
        )

        let first = try await sut.getAccount(byAddress: address)
        let second = try await sut.getAccount(byAddress: address)

        XCTAssertEqual(first.objectID, second.objectID)
    }
}

extension AdamantAccountsProviderTests {
    fileprivate func givenNodeReturns(publicKey: String?) {
        let account = AdamantAccount(
            address: Constants.address,
            unconfirmedBalance: .zero,
            balance: .zero,
            publicKey: publicKey,
            unconfirmedSignature: .zero,
            secondSignature: .zero,
            secondPublicKey: nil,
            multisignatures: nil,
            uMultisignatures: nil,
            isDummy: false
        )
        apiService.given(.getAccount(byAddress: .any, willReturn: .success(account)))
    }

    fileprivate func saveAccount(publicKey: String) {
        let account = CoreDataAccount(context: stack.container.viewContext)
        account.address = Constants.address
        account.publicKey = publicKey
        account.chatroom = Chatroom(context: stack.container.viewContext)
    }

    fileprivate func savedAccounts() -> [CoreDataAccount] {
        let request = NSFetchRequest<CoreDataAccount>(entityName: CoreDataAccount.entityName)
        return (try? stack.container.viewContext.fetch(request)) ?? []
    }

    fileprivate func assertInvalidPublicKey(
        _ action: () async throws -> CoreDataAccount,
        line: UInt = #line
    ) async {
        do {
            _ = try await action()
            XCTFail("Expected an error", line: line)
        } catch AccountsProviderError.invalidPublicKey(let address) {
            XCTAssertEqual(address, Constants.address, line: line)
        } catch {
            XCTFail("Unexpected error: \(error)", line: line)
        }
    }
}

private final class AddressBookServiceStub: AddressBookService {
    let hasChanges = false

    func set(name: String, for: String) async {}
    func getName(for key: String) -> String? { nil }
    func getName(for partner: BaseAccount?) -> String? { nil }
    func update() async -> AddressBookServiceResult? { nil }
    func saveIfNeeded() async {}
}

private enum Constants {
    static let address = "U11308139377216585699"
    static let publicKey = "be2704af45c99dcfffa15166436532c2124f9fa9f982de301a133132c83bcf89"
    static let strangerPublicKey = "48925aa0f16b59332426abb54b076b0d5ff641acaa89f504a8fc543ee5db13c5"
}
