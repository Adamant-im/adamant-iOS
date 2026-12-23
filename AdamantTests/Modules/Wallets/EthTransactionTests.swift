//
//  EthTransactionTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import BigInt
import Web3Core
import XCTest

@testable import Adamant
@testable import CommonKit

final class EthTransactionTests: XCTestCase {
    private let token = ERC20Token(
        symbol: "USDT",
        name: "Tether",
        contractAddress: "0xdac17f958d2ee523a2206206994597c13d831ec7",
        decimals: 6,
        naturalUnits: 6,
        defaultVisibility: true,
        defaultOrdinalLevel: nil,
        reliabilityGasPricePercent: 10,
        reliabilityGasLimitPercent: 10,
        increasedGasPricePercent: 0,
        defaultGasPriceGwei: 10,
        defaultGasLimit: 58000,
        warningGasPriceGwei: 25,
        transferDecimals: 6
    )
    private let recipient = "0xabfDF505fFd5587D9E7707dFB47F45AF1f03E275"
    private let anotherContract = "0xBA5CE20aE344CDBd6eAA01ffdDF1976d35Be142d"

    func test_tokenTransfer_isParsed() throws {
        let transaction = try makeTransaction(to: token.contractAddress, data: transferData(amount: 12_500_000))
            .asTransaction(for: token)

        XCTAssertEqual(transaction.to, recipient)
        XCTAssertEqual(transaction.value, 12.5)
        XCTAssertFalse(transaction.isError)
    }

    func test_transferOfAnotherToken_hasNoAmount() throws {
        let transaction = try makeTransaction(to: anotherContract, data: transferData(amount: 12_500_000))
            .asTransaction(for: token)

        XCTAssertEqual(transaction.to, anotherContract)
        XCTAssertNil(transaction.value)
    }

    func test_otherCallOfTokenContract_hasNoAmount() throws {
        // approve(address,uint256)
        let data = try Data([0x09, 0x5e, 0xa7, 0xb3]) + transferData(amount: 12_500_000).dropFirst(4)
        let transaction = try makeTransaction(to: token.contractAddress, data: data).asTransaction(for: token)

        XCTAssertNil(transaction.value)
    }

    func test_ethTransferWithTokenData_keepsEthAmount() throws {
        let transaction = try makeTransaction(to: recipient, value: 3, data: transferData(amount: BigUInt(10).power(18)))
            .asTransaction(for: nil)

        XCTAssertEqual(transaction.to, recipient)
        XCTAssertEqual(transaction.value, Decimal(string: "0.000000000000000003"))
    }

    func test_shortData_doesNotCrash() throws {
        for count in [1, 4, 35, 36, 67] {
            let data = try transferData(amount: 1).prefix(count)
            XCTAssertNil(ERC20TransferCall(data: data))
            XCTAssertNil(try makeTransaction(to: token.contractAddress, data: data).asTransaction(for: token).value)
            XCTAssertNotNil(try makeTransaction(to: recipient, data: data).asTransaction(for: nil).value)
        }
    }

    func test_historyItem_withShortContractRecipient_doesNotCrash() throws {
        let json = """
            {"time": 1, "txfrom": "0x1", "txto": "0x2", "gas": 21000, "gasprice": 1, "block": 1,
            "txhash": "\\\\x99", "value": 0, "contract_to": "abc", "contract_value": "ff"}
            """
        let transaction = try JSONDecoder().decode(EthTransactionShort.self, from: Data(json.utf8))

        XCTAssertEqual(transaction.to, "0xabc")
        XCTAssertEqual(transaction.contract_value, 255)
    }

    private func transferData(amount: BigUInt) throws -> Data {
        let address = try XCTUnwrap(EthereumAddress(recipient)).addressData
        let amount = amount.serialize()
        return Data([0xa9, 0x05, 0x9c, 0xbb])
            + Data(count: 12) + address
            + Data(count: 32 - amount.count) + amount
    }

    private func makeTransaction(to address: String, value: BigUInt = 0, data: Data) throws -> CodableTransaction {
        .init(type: .legacy, to: try XCTUnwrap(EthereumAddress(address)), value: value, data: data)
    }
}

extension CodableTransaction {
    fileprivate func asTransaction(for token: ERC20Token?) -> EthTransaction {
        asEthTransaction(
            date: nil,
            gasUsed: nil,
            gasPrice: nil,
            blockNumber: nil,
            confirmations: nil,
            receiptStatus: .ok,
            isOutgoing: false,
            for: token
        )
    }
}
