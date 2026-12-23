//
//  SignedStateTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

/// Wallet addresses of contacts come from nodes. A node must not be able to replace them.
final class SignedStateTests: XCTestCase {
    func test_ownRecord_isAccepted() throws {
        XCTAssertTrue(try makeRecord().isSignedState(key: Constants.key, senderId: Constants.address))
    }

    func test_changedRecord_isRejected() throws {
        let records = try [
            makeRecord(["value": "0x0000000000000000000000000000000000000001"]),
            makeRecord(["timestamp": 200_000_001]),
            makeRecord(["amount": 1]),
            makeRecord(["type": 8]),
            makeRecord(["type": 9 + 256]),
            makeRecord(["type": -1]),
            makeRecord(["stateType": 1]),
            makeRecord(["stateType": -1]),
            makeRecord(["signature": ""]),
            makeRecord(["signature": "00"]),
            makeRecord(["signature": String(repeating: "0", count: 128)]),
            makeRecord(["senderPublicKey": ""])
        ]

        for (index, record) in records.enumerated() {
            XCTAssertFalse(record.isSignedState(key: Constants.key, senderId: Constants.address), "\(index)")
        }
    }

    func test_recordOfAnotherKeyOrSender_isRejected() throws {
        let record = try makeRecord()
        XCTAssertFalse(record.isSignedState(key: "btc:address", senderId: Constants.address))
        XCTAssertFalse(record.isSignedState(key: Constants.key, senderId: "U1835325601873095435"))
    }
}

extension SignedStateTests {
    private func makeRecord(_ changes: [String: Any] = [:]) throws -> Transaction {
        let json: [String: Any] = [
            "id": "1",
            "type": changes["type"] ?? 9,
            "timestamp": changes["timestamp"] ?? 200_000_000,
            "senderId": Constants.address,
            "senderPublicKey": changes["senderPublicKey"] ?? Constants.publicKey,
            "amount": changes["amount"] ?? 0,
            "fee": 100_000,
            "signature": changes["signature"] ?? Constants.signature,
            "asset": [
                "state": [
                    "key": Constants.key,
                    "value": changes["value"] ?? "0xabfDF505fFd5587D9E7707dFB47F45AF1f03E275",
                    "type": changes["stateType"] ?? 0
                ]
            ]
        ]

        return try JSONDecoder().decode(Transaction.self, from: JSONSerialization.data(withJSONObject: json))
    }
}

/// Signed by `Keys.sign_state` in `scripts/demo_server.py`, which is independent from the code of the app
private enum Constants {
    static let key = "eth:address"
    static let address = "U6106828722890046633"
    static let publicKey = "7c1187097dd2adc6f8a24aaecd3763b047125e159ebf2598c16608f8947f1da1"
    static let signature =
        "c97a5ca73ea5cb6b850959f72d5f21392fa4f78e90a549e6c357ec9dc55418a5"
        + "bbdebbccee28d5b1f9e93a5261464fe36de1c0d42c227b1c68e11b14d7f66004"
}
