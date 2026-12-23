//
//  AdamantLinksTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

@testable import Adamant

final class AdamantLinksTests: XCTestCase {
    private let address = "U123456789012345"

    func test_link_keepsAllParameters() {
        for label in ["Kingsize pineapple pizza", "Пицца с ананасом", "100% = a&b"] {
            let link = AdamantUriTools.encode(
                request: .address(address: address, params: [.label(label), .message("Привет: 1?"), .amount(1.5)])
            )
            let result = link.getAdamantAddress()

            XCTAssertEqual(result?.address, address)
            XCTAssertEqual(result?.name, label)
            XCTAssertEqual(result?.message, "Привет: 1?")
            XCTAssertEqual(result?.amount, 1.5)
        }
    }

    func test_link_notEncoded() {
        let result = "https://msg.adamant.im?address=\(address)&label=Пицца с ананасом".getAdamantAddress()

        XCTAssertEqual(result?.address, address)
        XCTAssertEqual(result?.name, "Пицца с ананасом")
    }

    func test_legacyLink_keepsAllParameters() {
        for label in ["Kingsize pineapple pizza", "Пицца с ананасом"] {
            let link = AdamantUriTools.encode(
                request: .addressLegacy(address: address, params: [.label(label), .message("Привет: 1?")])
            )
            let result = link.getLegacyAdamantAddress()

            XCTAssertEqual(result?.address, address)
            XCTAssertEqual(result?.name, label)
            XCTAssertEqual(result?.message, "Привет: 1?")
        }
    }

    func test_legacyLink_withoutParameters() {
        XCTAssertEqual("adm:\(address)".getLegacyAdamantAddress()?.address, address)
        XCTAssertEqual(address.getLegacyAdamantAddress()?.address, address)
        XCTAssertNil("adm:12345".getLegacyAdamantAddress())
        XCTAssertNil("bitcoin:\(address)".getLegacyAdamantAddress())
    }

    func test_passphrase_isNotAddress() {
        let passphrase = "safe cabin draw case loud enlist toy smooth exchange chef clean whale"

        guard case .passphrase(passphrase) = AdamantUriTools.decode(uri: passphrase) else {
            return XCTFail("Not recognized")
        }
        XCTAssertNil(passphrase.getLegacyAdamantAddress())
    }
}
