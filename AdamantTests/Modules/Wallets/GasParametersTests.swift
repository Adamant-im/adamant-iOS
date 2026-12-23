//
//  GasParametersTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import BigInt
import XCTest

@testable import Adamant

final class GasParametersTests: XCTestCase {
    private struct Algorithm: ERC20GasAlgorithmComputable {
        var reliabilityGasPricePercent: BigUInt = 10
        var reliabilityGasLimitPercent: BigUInt = 20
        var increasedGasPricePercent: Decimal = 50
        var isIncreaseFeeEnabled = false
    }

    func test_makeGasParameters_usesOwnMarginForPriceAndLimit() {
        let gas = Algorithm().makeGasParameters(estimatedPrice: 1000, estimatedLimit: 21000)
        XCTAssertEqual(gas, .init(price: 1100, limit: 25200))
    }

    func test_makeGasParameters_smallMarginStaysSmall() {
        let gas = Algorithm(reliabilityGasPricePercent: 5, reliabilityGasLimitPercent: 5)
            .makeGasParameters(estimatedPrice: 1000, estimatedLimit: 21000)
        XCTAssertEqual(gas, .init(price: 1050, limit: 22050))
    }

    func test_makeGasParameters_zeroMargin() {
        let gas = Algorithm(reliabilityGasPricePercent: 0, reliabilityGasLimitPercent: 0)
            .makeGasParameters(estimatedPrice: 1000, estimatedLimit: 21000)
        XCTAssertEqual(gas, .init(price: 1000, limit: 21000))
    }

    func test_makeGasParameters_increasedFeeRaisesOnlyPrice() {
        let gas = Algorithm(isIncreaseFeeEnabled: true)
            .makeGasParameters(estimatedPrice: 1000, estimatedLimit: 21000)
        XCTAssertEqual(gas, .init(price: 1650, limit: 25200))
    }

    func test_fee_isPriceMultipliedByLimit() {
        XCTAssertEqual(GasParameters(price: 11_000_000_000, limit: 24200).fee, Decimal(string: "0.0002662"))
    }

    func test_asWei_keepsEveryDigit() throws {
        let amount = try XCTUnwrap(Decimal(string: "1234567.123456789012345678"))
        XCTAssertEqual(amount.asInteger(decimals: 18), BigUInt("1234567123456789012345678"))
    }

    func test_asWei_roundsDown() throws {
        let amount = try XCTUnwrap(Decimal(string: "0.0000000000000000019"))
        XCTAssertEqual(amount.asInteger(decimals: 18), 1)
    }

    func test_asWei_rejectsInvalidAmounts() {
        XCTAssertNil(Decimal.nan.asInteger(decimals: 18))
        XCTAssertNil(Decimal(-1).asInteger(decimals: 18))
    }
}
