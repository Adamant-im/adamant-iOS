//
//  WalletsDataTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import AdamantWalletsKit
import CommonKit
import UIKit
import XCTest

/// Checks the data that scripts/update_wallets.py copies from the adamant-wallets repository
final class WalletsDataTests: XCTestCase {
    private var storage: TokensStorage!

    override func setUp() {
        super.setUp()
        storage = .init()
        storage.loadTokens()
    }

    override func tearDown() {
        storage = nil
        super.tearDown()
    }

    func test_coinsWithWalletsInTheApp_areLoaded() {
        for symbol in ["ADM", "BTC", "ETH", "DOGE", "DASH"] {
            XCTAssertNotNil(storage[symbol], symbol)
        }

        let tokens = storage[.declared(.ethereum)]
        XCTAssertNotNil(tokens?["USDT"])
        XCTAssertNotNil(tokens?["USDC"])
    }

    func test_coins_haveSeveralNodesWithValidAddresses() throws {
        for symbol in ["ADM", "BTC", "ETH", "DOGE", "DASH"] {
            let nodes = try XCTUnwrap(storage[symbol]?.nodes?.list, symbol)
            XCTAssertGreaterThan(nodes.count, 1, symbol)
            nodes.forEach(checkAddresses)
        }

        let services = try XCTUnwrap(storage["ADM"]?.services)
        for list in [services.ipfsNode?.list, services.infoService?.list] {
            XCTAssertGreaterThan(try XCTUnwrap(list).count, 1)
            list?.forEach(checkAddresses)
        }
    }

    func test_mainCoinOfBlockchain_doesNotUseFeesOfTokens() throws {
        let coin = try XCTUnwrap(storage["ETH"])
        let token = try XCTUnwrap(storage[.declared(.ethereum)]?["USDT"])

        XCTAssertEqual(coin.type, "coin")
        XCTAssertLessThan(try XCTUnwrap(coin.defaultGasLimit), try XCTUnwrap(token.defaultGasLimit))
        XCTAssertLessThan(
            try XCTUnwrap(coin.reliabilityGasPricePercent),
            try XCTUnwrap(token.reliabilityGasPricePercent)
        )
        XCTAssertLessThan(
            try XCTUnwrap(coin.reliabilityGasLimitPercent),
            try XCTUnwrap(token.reliabilityGasLimitPercent)
        )
    }

    func test_admNodes_haveMinimalVersion() throws {
        let version = try XCTUnwrap(storage["ADM"]?.nodes?.minVersion)
        XCTAssertNotNil(Version(version))
    }

    func test_coinsAndTokens_haveImages() throws {
        let coins = storage.getCoinsAndChains().coins.values.filter { $0.createCoin }
        XCTAssertFalse(coins.isEmpty)

        for name in ["adamant", "bitcoin", "ethereum", "doge", "dash", "usdt", "usdc"] {
            for type in ["wallet", "wallet_row", "notification"] {
                XCTAssertNotNil(WalletsImageProvider.image(named: "\(name)_\(type)"), "\(name)_\(type)")
            }
        }
    }
}

extension WalletsDataTests {
    fileprivate func checkAddresses(_ node: CoinInfoDTO.Node) {
        for address in [node.url, node.altIp].compactMap({ $0 }) {
            let url = URL(string: address)
            XCTAssertNotNil(url?.host, address)
            XCTAssertTrue(["https", "http"].contains(url?.scheme), address)
        }
    }
}
