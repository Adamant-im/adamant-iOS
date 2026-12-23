//
//  ERC20WalletService+Send.swift
//  Adamant
//
//  Created by Anton Boyarkin on 06/07/2019.
//  Copyright © 2019 Adamant. All rights reserved.
//

import CommonKit
import UIKit
@preconcurrency import Web3Core
@preconcurrency import web3swift

import struct BigInt.BigUInt

extension ERC20WalletService: WalletServiceTwoStepSend {
    typealias T = CodableTransaction

    // MARK: Create & Send
    func createTransaction(
        recipient: String,
        amount: Decimal,
        fee: Decimal,
        comment: String?
    ) async throws -> CodableTransaction {
        guard let ethWallet = ethWallet else {
            throw WalletServiceError.notLogged
        }

        guard let ethRecipient = EthereumAddress(recipient) else {
            throw WalletServiceError.accountNotFound
        }

        guard let tokenAmount = amount.asInteger(decimals: token.naturalUnits) else {
            throw WalletServiceError.invalidAmount(amount)
        }

        guard let keystoreManager = await erc20ApiService.keystoreManager else {
            throw WalletServiceError.internalError(message: "Failed to get web3.provider.KeystoreManager", error: nil)
        }

        let provider = try await erc20ApiService.requestWeb3(
            waitsForConnectivity: false
        ) { web3 in web3.provider }.get()

        let resolver = PolicyResolver(provider: provider)

        // MARK: Create transaction

        var tx = try await erc20ApiService.requestERC20(token: token) { erc20 in
            try erc20.makeTransfer(
                from: ethWallet.ethAddress,
                to: ethRecipient,
                amount: tokenAmount
            )
        }.get()

        let gas = try await requestGasParameters(for: ethRecipient, confirmedFee: fee)

        let policies: Policies = Policies(
            gasLimitPolicy: .manual(gas.limit),
            gasPricePolicy: .manual(gas.price)
        )

        try await resolver.resolveAll(for: &tx, with: policies)

        try Web3Signer.signTX(
            transaction: &tx,
            keystore: keystoreManager,
            account: ethWallet.ethAddress,
            password: ERC20WalletService.walletPassword
        )

        return tx
    }

    func sendTransaction(_ transaction: CodableTransaction) async throws {
        guard let txEncoded = transaction.encode() else {
            throw WalletServiceError.internalError(message: .adamant.sharedErrors.unknownError, error: nil)
        }

        _ = try await erc20ApiService.requestWeb3(waitsForConnectivity: false) { web3 in
            try await web3.eth.send(raw: txEncoded)
        }.get()
    }
}

extension ERC20 {
    /// `transfer` of the library asks a node for the number of decimals, so a wrong node could change the amount.
    ///
    /// - Parameter amount: in the smallest units of the token
    func makeTransfer(from sender: EthereumAddress, to recipient: EthereumAddress, amount: BigUInt) throws -> CodableTransaction {
        transaction.from = sender
        transaction.to = address
        transaction.callOnBlock = .latest
        contract.transaction = transaction

        guard let operation = contract.createWriteOperation("transfer", parameters: [recipient, amount]) else {
            throw WalletServiceError.internalError(message: "Can't create a transfer of a token", error: nil)
        }

        return operation.transaction
    }
}
