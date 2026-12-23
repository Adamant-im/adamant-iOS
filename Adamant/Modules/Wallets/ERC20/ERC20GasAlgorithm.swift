//
//  ERC20GasAlgorithm.swift
//  Adamant
//
//  Created by Sergei Veretennikov on 28.02.2025.
//  Copyright © 2025 Adamant. All rights reserved.
//

import BigInt
import Foundation

struct GasParameters: Equatable {
    let price: BigUInt
    let limit: BigUInt

    var fee: Decimal {
        (price * limit).asDecimal(exponent: EthWalletService.currencyExponent)
    }
}

protocol ERC20GasAlgorithmComputable {
    var reliabilityGasPricePercent: BigUInt { get }
    var reliabilityGasLimitPercent: BigUInt { get }
    var increasedGasPricePercent: Decimal { get }
    var isIncreaseFeeEnabled: Bool { get }
}

extension ERC20GasAlgorithmComputable {
    /// Adds the reliability margins from `adamant-wallets` and the "Increase fee" option to raw node estimates
    func makeGasParameters(estimatedPrice: BigUInt, estimatedLimit: BigUInt) -> GasParameters {
        let reliablePrice = estimatedPrice.increased(byPercent: reliabilityGasPricePercent)
        let extraPricePercent =
            isIncreaseFeeEnabled
            ? BigUInt((increasedGasPricePercent as NSDecimalNumber).uintValue)
            : .zero

        return .init(
            price: reliablePrice.increased(byPercent: extraPricePercent),
            limit: estimatedLimit.increased(byPercent: reliabilityGasLimitPercent)
        )
    }
}

extension BigUInt {
    func increased(byPercent percent: BigUInt) -> BigUInt {
        self + self * percent / 100
    }
}
