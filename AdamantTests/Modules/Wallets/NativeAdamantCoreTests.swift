//
//  NativeAdamantCoreTests.swift
//  Adamant
//
//  Created by Christian Benua on 30.01.2025.
//  Copyright © 2025 Adamant. All rights reserved.
//

import CommonKit
import XCTest

final class NativeAdamantCoreTests: XCTestCase {
    func test_encodeMessage() throws {
        let (encryptedMessage, nonce) = try XCTUnwrap(
            NativeAdamantCore().encodeMessage(
                Constants.message,
                recipientPublicKey: Constants.publicKey,
                privateKey: Constants.privateKey
            )
        )

        let message = NativeAdamantCore().decodeMessage(
            rawMessage: encryptedMessage,
            rawNonce: nonce,
            senderPublicKey: Constants.publicKey,
            privateKey: Constants.privateKey
        )

        XCTAssertEqual(message, Constants.message)
    }

    func test_sign() {
        let signature = NativeAdamantCore().sign(
            transaction: Constants.transaction,
            senderId: Constants.senderPublicKey,
            keypair: Keypair(publicKey: Constants.senderPublicKey, privateKey: Constants.privateKey)
        )

        XCTAssertEqual(signature, Constants.expectedSignature)
    }

    // The same values are in the core of the web app

    func test_createKeypair() {
        let keypair = NativeAdamantCore().createKeypairFor(passphrase: WebVectors.passphrase, password: .empty)

        XCTAssertEqual(keypair?.publicKey, WebVectors.publicKey)
        XCTAssertEqual(keypair?.privateKey, WebVectors.privateKey)
    }

    func test_decodeMessage_encodedByWebApp() {
        let message = NativeAdamantCore().decodeMessage(
            rawMessage: "09af1ce7e5ed484ddca3c6d1410cbf4f793ea19210e7",
            rawNonce: "31caaee2d35dcbd8b614e9d6bf6095393cb5baed259e7e37",
            senderPublicKey: "9f895a201fd92cc60ef02d2117d53f00dc2981903cb64b2f214777269b882209",
            privateKey: WebVectors.privateKey
        )

        XCTAssertEqual(message, "common")
    }
}

private enum WebVectors {
    static let passphrase = "process gospel angry height between flat always clock suit refuse shove verb"
    static let publicKey = "8007a01493bb4b21ec67265769898eb19514d9427bd7b701f96bc9880a6e209f"
    static let privateKey = "9001490b166816af75a15a3e2b0174bfe3be3dfaa63147b4f780ed3ab90ffeab" + publicKey
}

private enum Constants {
    static let privateKey = "c2b4df1562b93e5e37bef8551d430a21736da9b021cad8e3eec54cfca05b8db2fdfa0ad06afc6445c8d2c63078cba7f6d079ee0367e764cf286f42ab955a4d67"
    static let publicKey = "1ed651ec1c686c23249dadb2cb656edd5f8e7d35076815d8a81c395c3eed1a85"
    static let message = "Sample encode message for testing"

    static let expectedSignature =
        "328870db4ae22f0b74c829a32ae16ed3191d6dbfb13077f2ec0b35ee005270d13ff0f615de7d9a5486c4f7a66d41c99e814a7e7d2a8611d140476573266e2503"

    static let transaction = NormalizedTransaction(
        type: .chatMessage,
        amount: 0,
        senderPublicKey: Constants.senderPublicKey,
        requesterPublicKey: nil,
        date: Date(timeIntervalSince1970: 1_738_267_672),
        recipientId: "U3716604363012166999",
        asset: TransactionAsset(
            chat: ChatAsset(
                message: "1507aaf7fdf4bdea3cf4e4df3d2476962be70102e2cac0961c25c1642713e2e14a0c8bf02e7f",
                ownMessage: "c488a53dff457feb4e46d83ae26c3821b9aa10d06a727eb5",
                type: .message
            )
        )
    )

    static let senderId = "U12686887375123482464"
    static let senderPublicKey = "fdfa0ad06afc6445c8d2c63078cba7f6d079ee0367e764cf286f42ab955a4d67"
}
