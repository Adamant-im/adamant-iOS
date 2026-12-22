//
//  RichMessageProviderWithStatusCheck.swift
//  Adamant
//
//  Created by Andrey Golubenko on 26.03.2023.
//  Copyright © 2023 Adamant. All rights reserved.
//

import CommonKit
import Foundation

struct TransactionStatusInfo {
    let sentDate: Date?
    let status: TransactionStatus

    /// `false` if nodes haven't answered, so nothing is known about the transaction
    var isChecked = true
}

extension TransactionStatusInfo {
    init(error: Error) {
        self.init(sentDate: nil, status: .pending, isChecked: !error.isNoAnswerFromNodes)
    }
}

extension Error {
    fileprivate var isNoAnswerFromNodes: Bool {
        switch self {
        case WalletServiceError.networkError, WalletServiceError.requestCancelled:
            true
        case WalletServiceError.apiError(let error):
            error.isNoAnswerFromNodes
        case ApiServiceError.networkError, ApiServiceError.requestCancelled, ApiServiceError.noEndpointsAvailable:
            true
        default:
            self is URLError || self is CancellationError
        }
    }
}
