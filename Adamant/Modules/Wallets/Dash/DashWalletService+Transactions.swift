//
//  DashWalletService+Transactions.swift
//  Adamant
//
//  Created by Anton Boyarkin on 11.04.2021.
//  Copyright © 2021 Adamant. All rights reserved.
//

import BitcoinKit
import CommonKit
import Foundation

extension DashWalletService {

    func getTransaction(by hash: String, waitsForConnectivity: Bool) async throws -> BTCRawTransaction {
        let result: BTCRawTransaction? = try await dashApiService.request(
            waitsForConnectivity: waitsForConnectivity
        ) { core, origin in
            let response = await core.sendRequestRPC(
                origin: origin,
                path: .empty,
                request: .init(
                    method: DashApiComand.rawTransactionMethod,
                    params: [.string(hash), .bool(true)]
                )
            )

            guard case .success(let data) = response else {
                return .failure(.accountNotFound)
            }

            let tx: BTCRawTransaction? = data.serialize()
            return .success(tx)
        }.get()

        if let transaction = result {
            return transaction
        } else {
            throw ApiServiceError.serverError(error: "Unaviable transaction")
        }
    }

    func getTransactions(by hashes: [String]) async throws -> [DashTransaction] {
        guard let address = wallet?.address else {
            throw ApiServiceError.notLogged
        }

        let params: [RpcRequest] = hashes.compactMap {
            .init(
                method: DashApiComand.rawTransactionMethod,
                params: [.string($0), .bool(true)]
            )
        }

        let result: [BTCRawTransaction] = try await dashApiService.request(waitsForConnectivity: false) { core, origin in
            let response = await core.sendRequestRPC(
                origin: origin,
                path: .empty,
                requests: params
            )

            guard case .success(let data) = response else {
                return .failure(.accountNotFound)
            }

            let res: [BTCRawTransaction] = data.compactMap {
                let tx: BTCRawTransaction? = $0.serialize()
                return tx
            }

            return .success(res)
        }.get()

        return result.compactMap {
            $0.asBtcTransaction(DashTransaction.self, for: address)
        }
    }

    func getBlockId(by hash: String?) async throws -> String {
        guard let hash = hash else {
            throw WalletServiceError.internalError(message: "Hash is empty", error: nil)
        }

        let result: BTCRPCServerResponce<BtcBlock> = try await dashApiService.request(waitsForConnectivity: false) { core, origin in
            await core.sendRequestJsonResponse(
                origin: origin,
                path: .empty,
                method: .post,
                parameters: DashGetBlockDTO(hash: hash),
                encoding: .json
            )
        }.get()

        if let block = result.result {
            return String(block.height)
        } else {
            throw WalletServiceError.internalError(message: "DASH: Parsing block error", error: nil)
        }
    }

    func getUnspentTransactions() async throws -> [UnspentTransaction] {
        guard let wallet = dashWallet else {
            throw WalletServiceError.internalError(message: "DASH Wallet not found", error: nil)
        }

        let response: BTCRPCServerResponce<[DashUnspentTransaction]> = try await dashApiService.request(waitsForConnectivity: false) {
            core,
            origin in
            await core.sendRequestJsonResponse(
                origin: origin,
                path: .empty,
                method: .post,
                parameters: DashGetUnspentTransactionDTO(address: wallet.address),
                encoding: .json
            )
        }.get()

        if let result = response.result {
            return result.map {
                $0.asUnspentTransaction(lockScript: wallet.addressEntity.lockingScript)
            }
        } else if let error = response.error?.message {
            throw WalletServiceError.remoteServiceError(message: error, error: nil)
        }

        throw WalletServiceError.internalError(
            message: "DASH Wallet: not a valid response",
            error: nil
        )
    }

}

// MARK: - Network Requests

extension DashWalletService {
    func requestTransactionsIds(for address: String) async throws -> [String] {
        let response: BTCRPCServerResponce<[String]> = try await dashApiService.request(waitsForConnectivity: false) {
            core,
            origin in
            await core.sendRequestJsonResponse(
                origin: origin,
                path: .empty,
                method: .post,
                parameters: DashGetAddressTransactionIds(address: address),
                encoding: .json
            )
        }.get()

        if let result = response.result {
            return result
        }

        throw WalletServiceError.internalError(message: "DASH Wallet: not a valid response", error: nil)
    }

}
