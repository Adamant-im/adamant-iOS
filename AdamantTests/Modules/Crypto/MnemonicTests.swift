//
//  MnemonicTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

@testable import Adamant

/// Public test vectors, nobody uses these passphrases
final class MnemonicTests: XCTestCase {
    func test_seed_matchesBIP39Vector() {
        let words = Array(repeating: "abandon", count: 11) + ["about"]

        XCTAssertEqual(
            Mnemonic.seed(mnemonic: words, passphrase: "TREZOR")?.hexString(),
            "c55257c360c07c72029aebc1b53c05ed0362ada38ead3e3e9efa3708e53495531f09a6987599d18264c1e1c92f2cf141630c7a3c4ab7c81b2f001698e7463b04"
        )
    }

    func test_keypair_isTheSameAsInOtherClients() {
        let keypair = NativeAdamantCore().createKeypairFor(
            passphrase: "process gospel angry height between flat always clock suit refuse shove verb",
            password: .empty
        )

        XCTAssertEqual(keypair?.publicKey, "8007a01493bb4b21ec67265769898eb19514d9427bd7b701f96bc9880a6e209f")
        XCTAssertEqual(
            keypair?.privateKey,
            "9001490b166816af75a15a3e2b0174bfe3be3dfaa63147b4f780ed3ab90ffeab8007a01493bb4b21ec67265769898eb19514d9427bd7b701f96bc9880a6e209f"
        )
    }

    func test_generatedPassphrase_isValid() throws {
        let words = try Mnemonic.generate()

        XCTAssertEqual(words.count, 12)
        XCTAssertTrue(AdamantUtilities.validateAdamantPassphrase(passphrase: words.joined(separator: " ")))
    }
}
