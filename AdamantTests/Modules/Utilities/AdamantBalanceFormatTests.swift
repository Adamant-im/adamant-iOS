//
//  AdamantBalanceFormatTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

final class AdamantBalanceFormatTests: XCTestCase {
    private let separator = Locale.current.decimalSeparator ?? "."

    func test_full() {
        let numbers = [
            "123": "123",
            "123.5": "123.5",
            "0.53": "0.53",
            "0.00000007": "0.00000007",
            "0.0000000699": "0.00000006",
            "34903483984": "34903483984",
            "9342034.5848984": "9342034.5848984",
            "-34.504": "-34.504"
        ]

        for (number, expected) in numbers {
            let formatted = AdamantBalanceFormat.full.format(Decimal(string: number)!, withCurrencySymbol: "ADM")
            XCTAssertEqual(formatted, expected.replacingOccurrences(of: ".", with: separator) + " ADM")
        }
    }

    func test_custom_neverRoundsUp() {
        let formatted = AdamantBalanceFormat.custom(4).format(Decimal(string: "1.99999")!)
        XCTAssertEqual(formatted, "1.9999".replacingOccurrences(of: ".", with: separator))
    }
}
