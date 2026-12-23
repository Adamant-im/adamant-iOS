//
//  TransactionStatusInfoTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

@testable import Adamant

final class TransactionStatusInfoTests: XCTestCase {
    func test_noAnswerFromNodes_isNotCheckOfTransaction() {
        let errors: [Error] = [
            WalletServiceError.networkError,
            WalletServiceError.requestCancelled,
            WalletServiceError.apiError(.noEndpointsAvailable(nodeGroupName: "BTC")),
            WalletServiceError.apiError(.networkError(error: URLError(.timedOut))),
            ApiServiceError.networkError(error: URLError(.notConnectedToInternet)),
            ApiServiceError.noEndpointsAvailable(nodeGroupName: "ETH"),
            URLError(.cannotConnectToHost),
            CancellationError()
        ]

        for error in errors {
            let info = TransactionStatusInfo(error: error)
            XCTAssertEqual(info.status, .pending)
            XCTAssertFalse(info.isChecked, "\(error)")
        }
    }

    func test_answerOfNode_isCheckOfTransaction() {
        let errors: [Error] = [
            WalletServiceError.transactionNotFound(reason: ""),
            WalletServiceError.apiError(.serverError(error: "Unknown transaction")),
            WalletServiceError.remoteServiceError(message: "", error: nil),
            ApiServiceError.serverError(error: "")
        ]

        for error in errors {
            let info = TransactionStatusInfo(error: error)
            XCTAssertEqual(info.status, .pending)
            XCTAssertTrue(info.isChecked, "\(error)")
        }
    }
}
