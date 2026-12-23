//
//  BitcoinKitCryptoTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import BitcoinKit
import XCTest

/// Expected values are calculated by an independent implementation: hashlib, textbook secp256k1 and RFC 6979.
/// Private keys are small numbers and hashes of public strings, nobody uses them.
final class BitcoinKitCryptoTests: XCTestCase {
    private struct Vector {
        let key: Data
        let compressed: Bool
        let wif: String
        let publicKey: String
        let keyHash: String
    }

    private let vectors: [Vector] = [
        .init(
            key: Data(repeating: 0, count: 31) + [1],
            compressed: true,
            wif: "KwDiBf89QgGbjEhKnhXJuH7LrciVrZi3qYjgd9M7rFU73sVHnoWn",
            publicKey: "0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798",
            keyHash: "751e76e8199196d454941c45d1b3a323f1433bd6"
        ),
        .init(
            key: Data(repeating: 0, count: 31) + [1],
            compressed: false,
            wif: "5HpHagT65TZzG1PH3CSu63k8DbpvD8s5ip4nEB3kEsreAnchuDf",
            publicKey: "0479be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798483ada7726a3c4655da4fbfc0e1108a8fd17b448a68554199c47d08ffb10d4b8",
            keyHash: "91b24bf9f5288532960ac687abb035127b1d28a5"
        ),
        .init(
            key: Crypto.sha256(Data("adamant-test-7".utf8)),
            compressed: true,
            wif: "KyCdKbQemFfsQKUP3vYaosoqKKtjNiKWpotnPuMgQhMuMvwGGsPR",
            publicKey: "03af1253993df77c70a979992d7a0f60d41e50f1c0fef21d08387624d03dc1d438",
            keyHash: "cb940654342223ad7ec03c3f90587708b77186c9"
        ),
        .init(
            key: Crypto.sha256(Data("adamant-test-7".utf8)),
            compressed: false,
            wif: "5JGKek95UhUqaNrhnyYAvfhWyiSKDApF1QmMhzB87jDtjqAkJDC",
            publicKey: "04af1253993df77c70a979992d7a0f60d41e50f1c0fef21d08387624d03dc1d43810ae40ef7aa666634c528b75bf6527fa5a9895836b074a2131b5baee14125107",
            keyHash: "e374e799d6477870284016b3795089bb5f6166d6"
        )
    ]

    func test_keys_matchReference() {
        for vector in vectors {
            let key = PrivateKey(data: vector.key, network: .mainnetBTC, isPublicKeyCompressed: vector.compressed)

            XCTAssertEqual(key.toWIF(), vector.wif)
            XCTAssertEqual(key.publicKey().data.hex, vector.publicKey)
            XCTAssertEqual(key.publicKey().hashP2pkh.hex, vector.keyHash)
        }
    }

    func test_ripemd160_matchesSpecification() {
        let hashes = [
            "": "9c1185a5c5e9fc54612808977ee8f548b2258d31",
            "a": "0bdc9d2d256b3ee9daae347be6f4dc835a467ffe",
            "abc": "8eb208f7e05d987a9b044a8e98c6b087f15a0bfc",
            "message digest": "5d0689ef49d2fae572b881b123a85ffa21595f36",
            "abcdefghijklmnopqrstuvwxyz": "f71c27109c692c1b56bbdceb5b9d2865b3708dbc",
            "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq": "12a053384a9c0c88e405a06c27dcf49ada62eb2b",
            String(repeating: "1234567890", count: 8): "9b752e45573d4b39f4dbd3323cab82bf63326bfb"
        ]

        for (message, hash) in hashes {
            XCTAssertEqual(Crypto.ripemd160(Data(message.utf8)).hex, hash)
        }
    }

    func test_signature_isDeterministic() throws {
        let key = PrivateKey(data: Crypto.sha256(Data("adamant-test-7".utf8)), network: .mainnetBTC)
        let message = Data((0..<7).map { UInt8(truncatingIfNeeded: $0 * 31 + 7) })
        let hash = Crypto.sha256sha256(message)

        let signature = try Crypto.sign(hash, privateKey: key)

        XCTAssertEqual(
            signature.hex,
            "304402207ebc038893d0a38377b4587609294a94449ab6d2ec3b85699ef92d29ea8eefd30220602291442bcbc42e809b99b84bd82795e4a56dad07fedf4320111213fd660f6c"
        )
        XCTAssertTrue(try Crypto.verifySignature(signature, message: hash, publicKey: key.publicKey().data))
        XCTAssertFalse(try Crypto.verifySignature(signature, message: Crypto.sha256(hash), publicKey: key.publicKey().data))
    }

    func test_invalidInput_isRejected() {
        let zero = Data(repeating: 0, count: 32)
        let tooLarge = Data(repeating: 0xff, count: 32)

        for key in [Data(), zero, tooLarge, zero + [1]] {
            XCTAssertNil(Crypto.publicKey(privateKey: key, compressed: true))
            XCTAssertThrowsError(try Crypto.sign(zero, privateKey: .init(data: key, network: .mainnetBTC)))
        }

        XCTAssertThrowsError(try Crypto.verifySignature(Data([0x30]), message: zero, publicKey: Data()))
    }

    func test_description_doesNotContainKey() {
        let key = PrivateKey(data: Crypto.sha256(Data("adamant-test-7".utf8)), network: .mainnetBTC)
        var dumped = ""
        dump(key, to: &dumped)

        for text in ["\(key)", String(reflecting: key), dumped] {
            XCTAssertFalse(text.contains(key.toWIF()))
            XCTAssertFalse(text.contains(key.data.hex))
        }
    }
}
