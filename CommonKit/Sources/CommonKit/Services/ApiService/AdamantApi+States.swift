//
//  AdamantApi+States.swift
//  Adamant
//
//  Created by Anokhov Pavel on 23.05.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import Foundation
import UIKit

extension ApiCommands {
    public static let States = (
        root: "/api/states",
        get: "/api/states/get",
        store: "/api/states/store"
    )
}

extension AdamantApiService {
    public static let KvsFee: Decimal = 0.001

    public func store(_ model: KVSValueModel, date: Date) async -> ApiServiceResult<UInt64> {
        let transaction = NormalizedTransaction(
            type: .state,
            amount: .zero,
            senderPublicKey: model.keypair.publicKey,
            requesterPublicKey: nil,
            date: date,
            recipientId: nil,
            asset: TransactionAsset(
                state: StateAsset(
                    key: model.key,
                    value: model.value,
                    type: .keyValue
                )
            )
        )

        guard
            let transaction = adamantCore.makeSignedTransaction(
                transaction: transaction,
                senderId: AdamantUtilities.generateAddress(
                    publicKey: model.keypair.publicKey
                ),
                keypair: model.keypair
            )
        else {
            return .failure(.internalError(error: InternalAPIError.signTransactionFailed))
        }

        // MARK: Send

        return await sendTransaction(
            path: ApiCommands.States.store,
            transaction: transaction
        )
    }

    public func get(key: String, sender: String) async -> ApiServiceResult<String?> {
        // MARK: 1. Prepare
        let parameters = [
            "senderId": sender,
            "orderBy": "timestamp:desc",
            "key": key
        ]

        let response: ApiServiceResult<ServerCollectionResponse<Transaction>>
        response = await request { [parameters] core, origin in
            let response: ApiServiceResult<ServerCollectionResponse<Transaction>> = await core.sendRequestJsonResponse(
                origin: origin,
                path: ApiCommands.States.get,
                method: .get,
                parameters: parameters,
                encoding: .url
            )

            return response.flatMap { response in
                guard let record = response.collection?.first, !record.isSignedState(key: key, senderId: sender) else {
                    return .success(response)
                }

                // The same as a broken node, so the next one will be asked
                return .failure(.networkError(error: AdamantError(message: "Wrong signature of \(key) from \(origin.asString())")))
            }
        }

        return
            response
            .flatMap { $0.resolved() }
            .map { $0.first?.asset.state?.value }
    }
}
