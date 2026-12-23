//
//  ERC20WalletService.swift
//  Adamant
//
//  Created by Anton Boyarkin on 26/06/2019.
//  Copyright © 2019 Adamant. All rights reserved.
//

import Alamofire
import Combine
import CommonKit
import Foundation
import Swinject
import UIKit
@preconcurrency import Web3Core
import web3swift

@preconcurrency import struct BigInt.BigUInt

final class ERC20WalletService: WalletCoreProtocol, ERC20GasAlgorithmComputable, @unchecked Sendable {
    // MARK: - Constants
    let addressRegex = try! NSRegularExpression(pattern: "^0x[a-fA-F0-9]{40}$")

    var minBalance: Decimal = 0
    var minAmount: Decimal = 0

    var tokenSymbol: String {
        token.symbol
    }

    var tokenName: String {
        token.name
    }

    var tokenLogo: UIImage {
        token.logo
    }

    static var tokenNetworkSymbol: String {
        "ERC20"
    }

    var consistencyMaxTime: Double {
        1200
    }

    var tokenContract: String {
        token.contractAddress
    }

    var tokenUniqueID: String {
        Self.tokenNetworkSymbol + tokenSymbol + tokenContract
    }

    var defaultVisibility: Bool {
        token.defaultVisibility
    }

    var defaultOrdinalLevel: Int? {
        token.defaultOrdinalLevel
    }

    var richMessageType: String {
        Self.richMessageType
    }

    var qqPrefix: String {
        EthWalletService.qqPrefix
    }

    var balanceCheckInterval: Int? {
        EthWalletService.balanceCheckInterval
    }

    var balanceValidInterval: Int? {
        EthWalletService.balanceValidInterval
    }

    var isSupportIncreaseFee: Bool {
        true
    }

    var isIncreaseFeeEnabled: Bool {
        increaseFeeService.isIncreaseFeeEnabled(for: tokenUniqueID)
    }

    var nodeGroups: [NodeGroup] {
        [.eth]
    }

    var transferDecimals: Int {
        token.transferDecimals
    }

    var explorerAddress: String {
        EthWalletService.explorerAddress
    }

    private(set) var blockchainSymbol: String = "ETH"
    private(set) var isDynamicFee: Bool = true
    private(set) var transactionFee: Decimal = 0.0
    private(set) var gasPrice: BigUInt = 0
    private(set) var gasLimit: BigUInt = 0
    private(set) var isWarningGasPrice = false

    var isTransactionFeeValid: Bool {
        ethWallet?.balance ?? 0 > transactionFee
    }

    var reliabilityGasPricePercent: BigUInt {
        BigUInt(token.reliabilityGasPricePercent)
    }

    var reliabilityGasLimitPercent: BigUInt {
        BigUInt(token.reliabilityGasLimitPercent)
    }

    var increasedGasPricePercent: Decimal {
        token.increasedGasPricePercent
    }

    static let transferGas: Decimal = 21000
    static let kvsAddress = "eth:address"

    static let walletPath = "m/44'/60'/3'/1"
    static let walletPassword = ""

    // MARK: - Dependencies
    weak var accountService: AccountService?
    var apiService: AdamantApiServiceProtocol!
    var erc20ApiService: ERC20ApiServiceProtocol!
    var dialogService: DialogService!
    var increaseFeeService: IncreaseFeeService!
    var vibroService: VibroService!
    var coreDataStack: CoreDataStack!
    var ethBIP32Service: EthBIP32ServiceProtocol!

    // MARK: - Notifications
    let serviceEnabledChanged: Notification.Name
    let transactionFeeUpdated: Notification.Name
    let serviceStateChanged: Notification.Name

    @MainActor
    private let walletUpdateSender = ObservableSender<Void>()
    @MainActor
    var walletUpdatePublisher: AnyObservable<Void> {
        walletUpdateSender.eraseToAnyPublisher()
    }

    // MARK: RichMessageProvider properties
    static let richMessageType = "erc20_transaction"
    var dynamicRichMessageType: String {
        return "\(self.token.symbol.lowercased())_transaction"
    }

    // MARK: - Properties

    let token: ERC20Token
    @Atomic private(set) var enabled = true
    @Atomic private var subscriptions = Set<AnyCancellable>()
    @Atomic private var cachedWalletAddress: [String: String] = [:]
    @Atomic private var balanceInvalidationSubscription: AnyCancellable?
    @Atomic private var feeRecipient: EthereumAddress?

    // MARK: - State
    @Atomic private(set) var state: WalletServiceState = .notInitiated

    private func setState(_ newState: WalletServiceState, silent: Bool = false) {
        guard newState != state else {
            return
        }

        state = newState

        if !silent {
            NotificationCenter.default.post(
                name: serviceStateChanged,
                object: self,
                userInfo: [AdamantUserInfoKey.WalletService.walletState: state]
            )
        }
    }

    private(set) var ethWallet: EthWallet?
    var wallet: WalletAccount? { return ethWallet }
    private var balanceObserver: NSObjectProtocol?

    @ObservableValue private(set) var historyTransactions: [TransactionDetails] = []
    @ObservableValue private(set) var hasMoreOldTransactions: Bool = true

    var transactionsPublisher: AnyObservable<[TransactionDetails]> {
        $historyTransactions.eraseToAnyPublisher()
    }

    var hasMoreOldTransactionsPublisher: AnyObservable<Bool> {
        $hasMoreOldTransactions.eraseToAnyPublisher()
    }

    @MainActor
    var hasEnabledNode: Bool {
        erc20ApiService.hasEnabledNode
    }

    @MainActor
    var hasEnabledNodePublisher: AnyObservable<Bool> {
        erc20ApiService.hasEnabledNodePublisher
    }

    @MainActor
    var hasAllowedNodePublisher: AnyObservable<Bool> {
        erc20ApiService.hasAllowedNodePublisher
    }

    private(set) lazy var coinStorage: CoinStorageService = AdamantCoinStorageService(
        coinId: tokenUniqueID,
        coreDataStack: coreDataStack,
        blockchainType: dynamicRichMessageType
    )

    init(token: ERC20Token) {
        self.token = token
        serviceEnabledChanged = Notification.Name("adamant.erc20Wallet.\(token.symbol).enabledChanged")
        transactionFeeUpdated = Notification.Name("adamant.erc20Wallet.\(token.symbol).feeUpdated")
        serviceStateChanged = Notification.Name("adamant.erc20Wallet.\(token.symbol).stateChanged")

        self.setState(.notInitiated)

        // Notifications
        addObservers()
    }

    func addObservers() {
        NotificationCenter.default
            .notifications(named: .AdamantAccountService.userLoggedIn, object: nil)
            .sink { @MainActor [weak self] _ in
                self?.update()
            }
            .store(in: &subscriptions)

        NotificationCenter.default
            .notifications(named: .AdamantAccountService.userLoggedOut, object: nil)
            .sink { @MainActor [weak self] _ in
                self?.ethWallet = nil
                if let balanceObserver = self?.balanceObserver {
                    NotificationCenter.default.removeObserver(balanceObserver)
                    self?.balanceObserver = nil
                }
                self?.coinStorage.clear()
                self?.hasMoreOldTransactions = true
                self?.historyTransactions = []
                self?.balanceInvalidationSubscription = nil
            }
            .store(in: &subscriptions)
    }

    func addTransactionObserver() {
        coinStorage.transactionsPublisher
            .sink { [weak self] transactions in
                self?.historyTransactions = transactions
            }
            .store(in: &subscriptions)
    }

    func update() {
        Task {
            await update()
        }
    }

    func resetBalanceAndUpdate() {
        Task {
            if let wallet = ethWallet {
                wallet.isBalanceInitialized = false
                await walletUpdateSender.send()
                await update()
            }
        }
    }

    @MainActor
    func update() async {
        guard let wallet = ethWallet else {
            return
        }

        switch state {
        case .notInitiated, .updating, .initiationFailed:
            return

        case .upToDate:
            setState(.updating)
        }

        if let balance = try? await getBalance(forAddress: wallet.ethAddress) {
            if wallet.balance < balance, wallet.isBalanceInitialized {
                vibroService.applyVibration(.success)
            }

            wallet.balance = balance
            markBalanceAsFresh(wallet)
        }

        walletUpdateSender.send()

        setState(.upToDate)

        await calculateFee()
    }

    func updateFee(recipient: String?) async {
        feeRecipient = recipient.flatMap { EthereumAddress($0) }
        await calculateFee()
    }

    /// Updates the displayed fee. Default gas values are fine here, but never for sending: see `requestGasParameters`
    func calculateFee() async {
        let recipient = feeRecipient
        async let price = try? getGasPrices()
        async let limit = try? getGasLimit(to: recipient)

        let parameters = makeGasParameters(
            estimatedPrice: await price ?? BigUInt(token.defaultGasPriceGwei).toWei(),
            estimatedLimit: await limit ?? BigUInt(token.defaultGasLimit)
        )

        guard !Task.isCancelled, recipient == feeRecipient else { return }
        setGasParameters(parameters)
    }

    /// Gas for a real transfer. Throws when a node can't estimate it: with a guessed limit
    /// the transfer may run out of gas, and its fee is spent anyway.
    /// Throws when the fee is much bigger than the one on the screen: a node must not decide how much a user pays.
    func requestGasParameters(for recipient: EthereumAddress, confirmedFee: Decimal) async throws -> GasParameters {
        async let price = getGasPrices()
        async let limit = getGasLimit(to: recipient)

        let parameters = makeGasParameters(
            estimatedPrice: try await price,
            estimatedLimit: try await limit
        )

        setGasParameters(parameters)
        guard parameters.fee <= confirmedFee * 2 else { throw WalletServiceError.feeIncreased }
        return parameters
    }

    private func setGasParameters(_ parameters: GasParameters) {
        gasPrice = parameters.price
        gasLimit = parameters.limit
        isWarningGasPrice = parameters.price >= BigUInt(token.warningGasPriceGwei).toWei()

        guard transactionFee != parameters.fee else { return }
        transactionFee = parameters.fee
        NotificationCenter.default.post(name: transactionFeeUpdated, object: self, userInfo: nil)
    }

    func validate(address: String) -> AddressValidationResult {
        return addressRegex.perfectMatch(with: address) ? .valid : .invalid(description: nil)
    }

    func getGasPrices() async throws -> BigUInt {
        try await erc20ApiService.requestWeb3(waitsForConnectivity: false) { web3 in
            try await web3.eth.gasPrice()
        }.get()
    }

    func getGasLimit(to address: EthereumAddress?) async throws -> BigUInt {
        guard let ethWallet = ethWallet else {
            throw WalletServiceError.internalError(message: "Can't get ethWallet service", error: nil)
        }

        guard let balance = ethWallet.balance.asInteger(decimals: token.naturalUnits) else {
            throw WalletServiceError.invalidAmount(ethWallet.balance)
        }

        let transaction = try await erc20ApiService.requestERC20(token: token) { erc20 in
            try erc20.makeTransfer(
                from: ethWallet.ethAddress,
                to: address ?? ethWallet.ethAddress,
                amount: balance
            )
        }.get()

        return try await erc20ApiService.requestWeb3(waitsForConnectivity: false) { web3 in
            try await web3.eth.estimateGas(for: transaction)
        }.get()
    }

    private func markBalanceAsFresh(_ wallet: EthWallet) {
        wallet.isBalanceInitialized = true

        balanceInvalidationSubscription = Task { [weak self] in
            guard let self = self else { return }
            try await Task.sleep(interval: Double(self.balanceValidInterval ?? Self.balanceCheckIntervalDefault) / 1000, pauseInBackground: true)
            wallet.isBalanceInitialized = false

            await self.walletUpdateSender.send()
        }.eraseToAnyCancellable()
    }
}

// MARK: - WalletInitiatedWithPassphrase
extension ERC20WalletService {
    func initWallet(withPassphrase passphrase: String, withPassword password: String) async throws -> WalletAccount {

        // MARK: 1. Prepare
        setState(.notInitiated)

        if enabled {
            enabled = false
            NotificationCenter.default.post(name: serviceEnabledChanged, object: self)
        }

        let keystore = try await ethBIP32Service.keyStore(passphrase: passphrase)

        guard let ethAddress = keystore.addresses?.first else {
            throw WalletServiceError.internalError(message: "ETH Wallet: failed to create Keystore", error: nil)
        }

        // MARK: 3. Update
        let eWallet = EthWallet(
            unicId: tokenUniqueID,
            address: ethAddress.address,
            ethAddress: ethAddress,
            keystore: keystore
        )
        ethWallet = eWallet

        if !enabled {
            enabled = true
            NotificationCenter.default.post(name: serviceEnabledChanged, object: self)
        }

        await walletUpdateSender.send()

        self.setState(.upToDate, silent: true)
        Task {
            await update()
        }
        return eWallet
    }

    func setInitiationFailed(reason: String) {
        setState(.initiationFailed(reason: reason))
        ethWallet = nil
    }
}

// MARK: - Dependencies
extension ERC20WalletService: SwinjectDependentService {
    @MainActor
    func injectDependencies(from container: Container) {
        accountService = container.resolve(AccountService.self)
        apiService = container.resolve(AdamantApiServiceProtocol.self)
        dialogService = container.resolve(DialogService.self)
        increaseFeeService = container.resolve(IncreaseFeeService.self)
        erc20ApiService = container.resolve(ERC20ApiService.self)
        vibroService = container.resolve(VibroService.self)
        coreDataStack = container.resolve(CoreDataStack.self)
        ethBIP32Service = container.resolve(EthBIP32ServiceProtocol.self)

        addTransactionObserver()
    }
}

// MARK: - Balances & addresses
extension ERC20WalletService {
    func getTransaction(by hash: String, waitsForConnectivity: Bool) async throws -> EthTransaction {
        let sender = wallet?.address
        let details = try await erc20ApiService.requestWeb3(waitsForConnectivity: waitsForConnectivity) { web3 in
            try await web3.eth.transactionDetails(hash)
        }.get()

        let receipt: TransactionReceipt? = try? await erc20ApiService.requestWeb3(waitsForConnectivity: waitsForConnectivity) { web3 in
            try await web3.eth.transactionReceipt(hash)
        }.get()

        let tx = details.transaction
        let isOutgoing: Bool = {
            guard let sender = sender else { return false }
            return tx.sender?.address == sender
        }()

        let timestamp: Date? = await {
            guard let blockNumber = receipt?.blockNumber else { return nil }
            let blockHex = "0x" + String(blockNumber, radix: 16)
            do {
                return try await erc20ApiService.fetchBlockTimestamp(blockNumberHex: blockHex)
            } catch {
                return nil
            }
        }()

        let confirmations: String? = await {
            guard let blockNumber = details.blockNumber else { return nil }
            do {
                let currentBlock = try await erc20ApiService.requestWeb3(waitsForConnectivity: waitsForConnectivity) { web3 in
                    try await web3.eth.blockNumber()
                }.get()
                // Another node may be a few blocks behind
                return String(currentBlock > blockNumber ? currentBlock - blockNumber : 0)
            } catch {
                return nil
            }
        }()

        return tx.asEthTransaction(
            date: timestamp,
            gasUsed: receipt?.gasUsed,
            gasPrice: receipt?.effectiveGasPrice,
            blockNumber: details.blockNumber.map { String($0) },
            confirmations: confirmations,
            receiptStatus: receipt?.status ?? .notYetProcessed,
            isOutgoing: isOutgoing,
            hash: tx.txHash ?? hash,
            for: self.token
        )
    }

    func getBalance(address: String) async throws -> Decimal {
        guard let address = EthereumAddress(address) else {
            throw WalletServiceError.internalError(message: "Incorrect address", error: nil)
        }

        return try await getBalance(forAddress: address)
    }

    func getBalance(forAddress address: EthereumAddress) async throws -> Decimal {
        let exponent = -token.naturalUnits

        let balance = try await erc20ApiService.requestERC20(token: token) { erc20 in
            try await erc20.getBalance(account: address)
        }.get()

        let value = balance.asDecimal(exponent: exponent)
        return value
    }

    func getWalletAddress(byAdamantAddress address: String) async throws -> String {
        if let address = cachedWalletAddress[address], !address.isEmpty {
            return address
        }

        let result = try await apiService.get(key: EthWalletService.kvsAddress, sender: address).get()

        guard let result = result else {
            throw WalletServiceError.walletNotInitiated(tokenName: self.tokenSymbol)
        }

        cachedWalletAddress[address] = result

        return result
    }
}

#if DEBUG
    extension ERC20WalletService {
        /// For tests only
        func setWalletForTests(_ wallet: EthWallet?) {
            self.ethWallet = wallet
        }
    }
#endif

extension ERC20WalletService {
    func getTransactionsHistory(
        address: String,
        offset: Int = .zero,
        limit: Int = 100
    ) async throws -> [EthTransactionShort] {
        guard let address = self.ethWallet?.address else {
            throw WalletServiceError.internalError(message: "Can't get address", error: nil)
        }

        // Request
        let request =
            "(txto.eq.\(token.contractAddress),or(txfrom.eq.\(address.lowercased()),contract_to.eq.000000000000000000000000\(address.lowercased().replacingOccurrences(of: "0x", with: ""))))"

        // MARK: Request
        let txQueryParameters = [
            "limit": String(limit),
            "and": request,
            "offset": String(offset),
            "order": "time.desc"
        ]

        var transactions: [EthTransactionShort] = try await erc20ApiService.requestApiCore(waitsForConnectivity: false) { core, origin in
            await core.sendRequestJsonResponse(
                origin: origin,
                path: EthWalletService.transactionsListApiSubpath,
                method: .get,
                parameters: txQueryParameters,
                encoding: .url
            )
        }.get()

        transactions.sort { $0.date.compare($1.date) == .orderedDescending }
        return transactions
    }

    func loadTransactions(offset: Int, limit: Int) async throws -> Int {
        let trs = try await getTransactionsHistory(offset: offset, limit: limit)

        guard trs.count > 0 else {
            hasMoreOldTransactions = false
            return .zero
        }

        coinStorage.append(trs)

        return trs.count
    }

    func getTransactionsHistory(offset: Int, limit: Int) async throws -> [TransactionDetails] {
        guard let address = wallet?.address else {
            throw WalletServiceError.accountNotFound
        }

        let trs = try await getTransactionsHistory(
            address: address,
            offset: offset,
            limit: limit
        )

        guard trs.count > 0 else {
            hasMoreOldTransactions = false
            return []
        }

        let newTrs = trs.map { transaction in
            let isOutgoing = transaction.from == address
            let exponent = -token.naturalUnits

            return SimpleTransactionDetails(
                txId: transaction.hash,
                senderAddress: transaction.from,
                recipientAddress: transaction.to,
                dateValue: transaction.date,
                amountValue: transaction.contract_value.asDecimal(exponent: exponent),
                feeValue: transaction.gasUsed * transaction.gasPrice,
                confirmationsValue: nil,
                blockValue: nil,
                isOutgoing: isOutgoing,
                transactionStatus: TransactionStatus.notInitiated,
                nonceRaw: nil
            )
        }

        return newTrs
    }

    func getLocalTransactionHistory() -> [TransactionDetails] {
        historyTransactions
    }

    func updateStatus(for id: String, status: TransactionStatus?) {
        coinStorage.updateStatus(for: id, status: status)
    }
}
