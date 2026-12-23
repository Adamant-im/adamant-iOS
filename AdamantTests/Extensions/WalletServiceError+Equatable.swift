//
//  WalletServiceError+Equatable.swift
//  Adamant
//
//  Created by Christian Benua on 10.01.2025.
//  Copyright © 2025 Adamant. All rights reserved.
//

@testable import Adamant

extension WalletServiceError: @retroactive Equatable {
    public static func == (lhs: Adamant.WalletServiceError, rhs: Adamant.WalletServiceError) -> Bool {
        switch (lhs, rhs) {
        case (.notLogged, .notLogged), (.notEnoughMoney, .notEnoughMoney), (.networkError, .networkError),
            (.accountNotFound, .accountNotFound), (.walletNotInitiated, .walletNotInitiated),
            (.requestCancelled, .requestCancelled), (.dustAmountError, .dustAmountError):
            return true
        case (.invalidAmount(let lhsValue), invalidAmount(let rhsValue)):
            return lhsValue == rhsValue
        case (.transactionNotFound(let lhsValue), transactionNotFound(let rhsValue)):
            return lhsValue == rhsValue
        case (.apiError, .apiError):
            return true
        case (.remoteServiceError(let lhsValue, _), .remoteServiceError(let rhsValue, _)):
            return lhsValue == rhsValue
        case (.internalError(let lhsValue, _), .internalError(let rhsValue, _)):
            return lhsValue == rhsValue
        case (.notLogged, _), (.notEnoughMoney, _), (.networkError, _), (.accountNotFound, _), (.walletNotInitiated, _),
            (.requestCancelled, _), (.dustAmountError, _), (.invalidAmount, _), (.transactionNotFound, _),
            (.apiError, _), (.remoteServiceError, _), (.internalError, _):
            return false
        }
    }
}
