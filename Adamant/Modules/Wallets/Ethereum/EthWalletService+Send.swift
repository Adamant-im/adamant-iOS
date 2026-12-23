//
//  EthWalletService+Send.swift
//  Adamant
//
//  Created by Anokhov Pavel on 21.08.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import CommonKit
import UIKit
@preconcurrency import Web3Core
@preconcurrency import web3swift

import struct BigInt.BigUInt

extension CodableTransaction: RawTransaction {
    var txHash: String? {
        guard let hash = hash?.hex else { return nil }
        return "0x\(hash)"
    }
}

extension EthWalletService: WalletServiceTwoStepSend {
    typealias T = CodableTransaction

    func createTransaction(
        recipient: String,
        amount: Decimal,
        fee: Decimal,
        comment: String?
    ) async throws -> CodableTransaction {
        try await ethApiService.requestWeb3(waitsForConnectivity: false) { [weak self] web3 in
            guard let self = self else { throw WalletServiceError.internalError(.unknownError) }
            return try await createTransaction(recipient: recipient, amount: amount, fee: fee, web3: web3)
        }.get()
    }

    // MARK: Create & Send
    private func createTransaction(
        recipient: String,
        amount: Decimal,
        fee: Decimal,
        web3: Web3
    ) async throws -> CodableTransaction {
        guard let ethWallet = ethWallet else {
            throw WalletServiceError.notLogged
        }

        guard let ethRecipient = EthereumAddress(recipient) else {
            throw WalletServiceError.accountNotFound
        }

        guard let bigUIntAmount = amount.asInteger(decimals: -Self.currencyExponent) else {
            throw WalletServiceError.invalidAmount(amount)
        }

        guard let keystoreManager = web3.provider.attachedKeystoreManager else {
            throw WalletServiceError.internalError(message: "Failed to get web3.provider.KeystoreManager", error: nil)
        }

        let provider = web3.provider

        // MARK: Create contract

        guard let contract = web3.contract(Web3.Utils.coldWalletABI, at: ethRecipient),
            var tx = contract.createWriteOperation()?.transaction
        else {
            throw WalletServiceError.internalError(message: "ETH Wallet: Send - contract loading error", error: nil)
        }

        tx.from = ethWallet.ethAddress
        tx.to = ethRecipient
        tx.value = bigUIntAmount

        let gas = try await requestGasParameters(for: ethRecipient, confirmedFee: fee)

        let resolver = PolicyResolver(provider: provider)
        let policies: Policies = Policies(
            gasLimitPolicy: .manual(gas.limit),
            gasPricePolicy: .manual(gas.price)
        )

        do {
            try await resolver.resolveAll(for: &tx, with: policies)

            try Web3Signer.signTX(
                transaction: &tx,
                keystore: keystoreManager,
                account: ethWallet.ethAddress,
                password: EthWalletService.walletPassword
            )

            return tx
        } catch {
            throw WalletServiceError.internalError(message: "Transaction sign error", error: error)
        }
    }

    func sendTransaction(_ transaction: CodableTransaction) async throws {
        guard let txEncoded = transaction.encode() else {
            throw WalletServiceError.internalError(message: .adamant.sharedErrors.unknownError, error: nil)
        }

        _ = try await ethApiService.requestWeb3(waitsForConnectivity: false) { web3 in
            try await web3.eth.send(raw: txEncoded)
        }.get()
    }
}

extension Decimal {
    /// Exact amount in the smallest units of a coin, such as wei.
    /// `Double` holds only about 16 significant digits, so it must not be used here.
    func asInteger(decimals: Int) -> BigUInt? {
        guard isFinite, self >= .zero else { return nil }

        var amount = self * pow(10, decimals)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &amount, .zero, .down)
        return BigUInt("\(rounded)")
    }
}
