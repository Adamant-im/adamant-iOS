//
//  AdamantUtilitiesTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

@testable import Adamant

final class AdamantUtilitiesTests: XCTestCase {
    func test_validateAddress_acceptsFromSixToTwentyDigits() {
        for address in ["U123456", "U1234567890123456", "U12345678901234567890"] {
            XCTAssertEqual(AdamantUtilities.validateAdamantAddress(address: address), .valid, address)
        }
    }

    func test_validateAddress_rejectsMalformedAddresses() {
        let addresses = [
            "", "U12345", "U123456789012345678901", "B12345678910", "12345678910", "1U2345678910", "u1234567890",
            "U12345d67890", " U1234567890", "U1234567890 ", "U1234567890\n", "U1234567890\u{301}", "U123456789😀"
        ]

        for address in addresses {
            XCTAssertEqual(AdamantUtilities.validateAdamantAddress(address: address), .invalid, address)
        }
    }

    func test_validatePassphrase() {
        let passphrase = "bring hurry funny hamster fever observe cat property crawl mule course lizard"

        XCTAssertTrue(AdamantUtilities.validateAdamantPassphrase(passphrase: passphrase))
        XCTAssertFalse(AdamantUtilities.validateAdamantPassphrase(passphrase: passphrase + " cat"))
        XCTAssertFalse(AdamantUtilities.validateAdamantPassphrase(passphrase: passphrase + "\n"))
        XCTAssertFalse(AdamantUtilities.validateAdamantPassphrase(passphrase: passphrase.uppercased()))
        XCTAssertFalse(AdamantUtilities.validateAdamantPassphrase(passphrase: passphrase.replacingOccurrences(of: "bring", with: "brin")))
        XCTAssertFalse(AdamantUtilities.validateAdamantPassphrase(passphrase: "bring hurry funny"))
    }

    func test_generateAddress() {
        let addresses = [
            "be2704af45c99dcfffa15166436532c2124f9fa9f982de301a133132c83bcf89": "U11308139377216585699",
            "48925aa0f16b59332426abb54b076b0d5ff641acaa89f504a8fc543ee5db13c5": "U7496679459594103068",
            "e66deb0f23c1a790277a9ee9cbb640639aef94ce09e5118579e8801e3482b888": "U352167198766499766",
            "7e763ae1696a65c59ebe10f3203c1125ab3887eba97ac5e86b1bd7e61cd98a28": "U15771801756709905143"
        ]

        for (publicKey, address) in addresses {
            XCTAssertEqual(AdamantUtilities.generateAddress(publicKey: publicKey), address)
        }
    }
}
