//
//  PublicKeyTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

final class PublicKeyTests: XCTestCase {
    private let core = NativeAdamantCore()

    func test_generateAddress() {
        for (publicKey, address) in Constants.accounts {
            XCTAssertEqual(AdamantUtilities.generateAddress(publicKey: publicKey), address)
        }
    }

    func test_isPublicKey_acceptsOwnKey() {
        for (publicKey, address) in Constants.accounts {
            XCTAssertTrue(AdamantUtilities.isPublicKey(publicKey, ownedBy: address))
        }
    }

    func test_isPublicKey_rejectsStrangerKey() {
        XCTAssertFalse(AdamantUtilities.isPublicKey(Constants.accounts[0].publicKey, ownedBy: Constants.accounts[1].address))
    }

    func test_isPublicKey_rejectsMalformedKeys() {
        let key = Constants.accounts[0].publicKey
        let malformedKeys = ["", "0", "dummyU123", String(key.dropLast(2)), key + "00", "zz" + key.dropFirst(2), String(repeating: "я", count: 32)]

        for malformedKey in malformedKeys {
            let address = AdamantUtilities.generateAddress(publicKey: malformedKey)
            XCTAssertFalse(AdamantUtilities.isPublicKey(malformedKey, ownedBy: address), malformedKey)
        }
    }

    func test_builtInContactKeysMatchAddresses() {
        // The welcome chat is local, its address doesn't exist in the blockchain
        for contact in AdamantContacts.allCases where contact != .adamantWelcomeWallet {
            guard let publicKey = contact.publicKey, contact.address.first == "U" else { continue }
            XCTAssertTrue(AdamantUtilities.isPublicKey(publicKey, ownedBy: contact.address), contact.address)
        }
    }

    func test_encodeMessage_rejectsMalformedKeysWithoutCrash() throws {
        let sender = try XCTUnwrap(core.createKeypairFor(passphrase: Constants.passphrase, password: .empty))

        for publicKey in ["", "00", "dummyU123", Constants.accounts[0].publicKey + "00"] {
            XCTAssertNil(core.encodeMessage("text", recipientPublicKey: publicKey, privateKey: sender.privateKey))
        }
        XCTAssertNil(core.encodeMessage("text", recipientPublicKey: sender.publicKey, privateKey: "00"))
    }

    func test_encodeMessage_roundTrip() throws {
        let sender = try XCTUnwrap(core.createKeypairFor(passphrase: Constants.passphrase, password: .empty))
        let recipient = try XCTUnwrap(core.createKeypairFor(passphrase: Constants.otherPassphrase, password: .empty))
        let encoded = try XCTUnwrap(
            core.encodeMessage("text 👋", recipientPublicKey: recipient.publicKey, privateKey: sender.privateKey)
        )

        XCTAssertEqual(
            core.decodeMessage(
                rawMessage: encoded.message,
                rawNonce: encoded.nonce,
                senderPublicKey: sender.publicKey,
                privateKey: recipient.privateKey
            ),
            "text 👋"
        )
    }

    func test_transaction_hasValidSenderKey() throws {
        let account = Constants.accounts[0]
        XCTAssertTrue(try makeTransaction(senderId: account.address, senderPublicKey: account.publicKey).hasValidSenderKey)
        XCTAssertFalse(
            try makeTransaction(senderId: Constants.accounts[1].address, senderPublicKey: account.publicKey).hasValidSenderKey
        )
    }

    func test_transaction_malformedNumbersThrowInsteadOfCrash() {
        XCTAssertThrowsError(try makeTransaction(id: "not a number"))
        XCTAssertThrowsError(try makeTransaction(timestamp: UInt64.max))
    }

    func test_transaction_wrongMillisecondsAreReplaced() throws {
        XCTAssertEqual(try makeTransaction(timestampMs: "1504371601500").timestampMs, 1_504_371_601_500)

        for value in ["18446744073709551615", "-1", "null"] {
            let transaction = try makeTransaction(timestampMs: value)
            XCTAssertEqual(transaction.timestampMs, transaction.timestamp * 1000)
        }
    }

    private func makeTransaction(
        id: String = "1",
        timestamp: UInt64 = 1,
        timestampMs: String = "null",
        senderId: String = "U1",
        senderPublicKey: String = ""
    ) throws -> Transaction {
        let json = """
            {"id":"\(id)","type":0,"timestamp":\(timestamp),"timestampMs":\(timestampMs),"senderPublicKey":"\(senderPublicKey)","senderId":"\(senderId)",
            "amount":0,"fee":0,"asset":{}}
            """
        return try JSONDecoder().decode(Transaction.self, from: Data(json.utf8))
    }
}

private enum Constants {
    static let passphrase = "process gospel angry height between flat always clock suit refuse shove verb"
    static let otherPassphrase = "village lunch say patrol glow first hurt shiver name method dolphin dead"

    static let accounts: [(publicKey: String, address: String)] = [
        ("be2704af45c99dcfffa15166436532c2124f9fa9f982de301a133132c83bcf89", "U11308139377216585699"),
        ("48925aa0f16b59332426abb54b076b0d5ff641acaa89f504a8fc543ee5db13c5", "U7496679459594103068"),
        ("e66deb0f23c1a790277a9ee9cbb640639aef94ce09e5118579e8801e3482b888", "U352167198766499766")
    ]
}
