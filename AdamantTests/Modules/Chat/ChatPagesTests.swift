//
//  ChatPagesTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import SwiftyMocky
import XCTest

@testable import Adamant

/// The app loads chats and messages page by page. A broken or hostile node must not make it send requests forever.
final class ChatPagesTests: XCTestCase {
    private var apiService: AdamantApiServiceProtocolMock!
    private var sut: AdamantChatsProvider!

    override func setUp() async throws {
        try await super.setUp()
        apiService = AdamantApiServiceProtocolMock()

        let accountService = AccountServiceMock()
        accountService.given(.account(getter: Constants.account))
        accountService.given(.keypair(getter: Keypair(publicKey: "", privateKey: "")))

        sut = AdamantChatsProvider(
            accountService: accountService,
            apiService: apiService,
            socketService: SocketServiceStub(),
            stack: try InMemoryCoreDataStack(modelUrl: AdamantResources.coreDataModel),
            adamantCore: AdamantCoreMock(),
            accountsProvider: await AccountsProviderMock(),
            transactionService: ChatTransactionServiceMock(),
            SecureStore: SecureStoreStub(),
            walletServiceCompose: AdamantWalletServiceCompose(wallets: []),
            chatUpdatingNotificator: ChatUpdatingNotificator()
        )
    }

    override func tearDown() async throws {
        sut = nil
        apiService = nil
        try await super.tearDown()
    }

    func test_chats_nextPageIsNeeded_whenNodeHasMore() async throws {
        givenChats(try makePage(["chats": [[:], [:]], "count": 5]))

        await sut.getChatRooms(offset: nil)

        await assertChats(loaded: 2, max: 5)
    }

    func test_chats_emptyPageIsTheEnd_whenNodePromisesMore() async throws {
        givenChats(
            try makePage(["chats": [[:], [:]], "count": 5]),
            next: try makePage(["chats": [], "count": 5])
        )

        await sut.getChatRooms(offset: nil)
        await sut.getChatRooms(offset: 2)

        await assertChats(loaded: 2, max: 2)
    }

    func test_chats_answerWithErrorIsNotTheEnd() async throws {
        givenChats(
            try makePage(["chats": [[:], [:]], "count": 5]),
            next: try makePage(["success": false, "error": "Try later"])
        )

        await sut.getChatRooms(offset: nil)
        await sut.getChatRooms(offset: 2)

        await assertChats(loaded: 2, max: 5)
    }

    func test_messages_emptyPageIsTheEnd_whenNodePromisesMore() async throws {
        givenMessages(try makePage(["messages": [], "count": 5]))

        await sut.getChatMessages(with: Constants.partner, offset: nil)

        let loaded = await sut.chatLoadedMessages[Constants.partner] ?? 0
        let max = await sut.chatMaxMessages[Constants.partner] ?? 0
        XCTAssertGreaterThanOrEqual(loaded, max)
    }

    func test_searchOfMessage_stops_whenNodeRepeatsThePage() async throws {
        givenMessages(try makePage(["messages": (1...50).map(makeMessage), "count": 1000]))

        do {
            try await sut.loadTransactionsUntilFound("100", recipient: Constants.partner)
            XCTFail("There is no such message")
        } catch {
            apiService.verify(
                .getChatMessages(address: .any, addressRecipient: .any, offset: .any, limit: .any),
                count: 2
            )
        }
    }
}

extension ChatPagesTests {
    private func givenChats(_ first: ChatRooms, next: ChatRooms? = nil) {
        apiService.given(
            .getChatRooms(
                address: .any,
                offset: .any,
                waitsForConnectivity: .any,
                willReturn: .success(first),
                .success(next ?? first)
            )
        )
    }

    private func givenMessages(_ page: ChatRooms) {
        apiService.given(
            .getChatMessages(
                address: .any,
                addressRecipient: .any,
                offset: .any,
                limit: .any,
                willReturn: .success(page)
            )
        )
    }

    private func makeMessage(id: Int) -> [String: Any] {
        [
            "id": String(id),
            "type": 8,
            "timestamp": 1,
            "senderId": Constants.partner,
            "senderPublicKey": "",
            "amount": 0,
            "fee": 0,
            "asset": [:]
        ]
    }

    private func makePage(_ json: [String: Any]) throws -> ChatRooms {
        try JSONDecoder().decode(ChatRooms.self, from: JSONSerialization.data(withJSONObject: json))
    }

    private func assertChats(loaded: Int, max: Int, line: UInt = #line) async {
        let loadedCount = await sut.roomsLoadedCount
        let maxCount = await sut.roomsMaxCount
        XCTAssertEqual(loadedCount, loaded, line: line)
        XCTAssertEqual(maxCount, max, line: line)
    }
}

private final class SocketServiceStub: SocketService, @unchecked Sendable {
    var currentNode: Node? { nil }
    func connect(address: String, handler: @escaping @Sendable (ApiServiceResult<Transaction>) -> Void) {}
    func disconnect() {}
}

private final class SecureStoreStub: SecureStore, @unchecked Sendable {
    func get<T: Decodable>(_: String) -> T? { nil }
    func set<T: Encodable>(_: T, for _: String) {}
    func remove(_: String) {}
}

private enum Constants {
    static let partner = "U9821606738809290000"
    static let account = AdamantAccount(
        address: "U3716604363012166999",
        unconfirmedBalance: 0,
        balance: 0,
        publicKey: nil,
        unconfirmedSignature: 0,
        secondSignature: 0,
        secondPublicKey: nil,
        multisignatures: nil,
        uMultisignatures: nil,
        isDummy: false
    )
}
