//
//  AdamantCoinStorageServiceTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import CoreData
import XCTest

@testable import Adamant

@MainActor
final class AdamantCoinStorageServiceTests: XCTestCase {
    private var stack: InMemoryCoreDataStack!
    private var sut: AdamantCoinStorageService!

    override func setUp() async throws {
        try await super.setUp()
        stack = try InMemoryCoreDataStack(modelUrl: AdamantResources.coreDataModel)
        sut = makeSUT(coinId: "BTC")
    }

    override func tearDown() async throws {
        sut = nil
        stack = nil
        try await super.tearDown()
    }

    func test_append_savesEveryTransactionOnce() {
        sut.append([makeTransaction("1"), makeTransaction("2"), makeTransaction("1")])
        sut.append([makeTransaction("2"), makeTransaction("3")])

        XCTAssertEqual(savedTransactions().map { $0.transactionId }.sorted(), ["1", "2", "3"])
    }

    func test_updateStatus_changesOnlyTransactionOfTheCoin() {
        let otherStorage = makeSUT(coinId: "DOGE")
        otherStorage.append(makeTransaction("1"))
        sut.append(makeTransaction("1"))

        sut.updateStatus(for: "1", status: .success)

        let statuses = savedTransactions().reduce(into: [String: TransactionStatus]()) {
            $0[$1.coinId ?? .empty] = $1.transactionStatus
        }
        XCTAssertEqual(statuses, ["BTC": .success, "DOGE": .pending])
    }
}

extension AdamantCoinStorageServiceTests {
    fileprivate func makeSUT(coinId: String) -> AdamantCoinStorageService {
        .init(coinId: coinId, coreDataStack: stack, blockchainType: coinId)
    }

    fileprivate func makeTransaction(_ id: String) -> SimpleTransactionDetails {
        .init(
            txId: id,
            senderAddress: "sender",
            recipientAddress: "recipient",
            dateValue: Date(timeIntervalSince1970: 1_700_000_000),
            amountValue: 1,
            isOutgoing: true,
            transactionStatus: .pending,
            nonceRaw: nil
        )
    }

    fileprivate func savedTransactions() -> [CoinTransaction] {
        let request = NSFetchRequest<CoinTransaction>(entityName: CoinTransaction.entityCoinName)
        return (try? stack.container.viewContext.fetch(request)) ?? []
    }
}
