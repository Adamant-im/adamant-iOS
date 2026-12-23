//
//  TxStatusService.swift
//  Adamant
//
//  Created by Andrew G on 18.10.2024.
//  Copyright © 2024 Adamant. All rights reserved.
//

import Combine
import CommonKit
import CoreData
import Foundation

@TransactionsStatusActor
final class TxStatusService: TxStatusServiceProtocol {
    private let walletService: WalletService
    private let saveStatus: @TransactionsStatusActor (NSManagedObjectID, TransactionStatus) -> Void
    private let dismissService: @TransactionsStatusActor (AnyObject) -> Void

    private var originalTransaction: CoinTransaction?
    private var richTransactions: [String: RichMessageTransaction] = .init()
    private var status: TransactionStatus = .notInitiated
    private var oldPendingAttempts: Int = .zero
    private var isLastAttemptChecked = true
    private var txSentDate: Date?
    private var subscription: AnyCancellable?

    init(
        transaction: CoinTransaction,
        walletService: WalletService,
        saveStatus: @TransactionsStatusActor @escaping (NSManagedObjectID, TransactionStatus) -> Void,
        dismissService: @TransactionsStatusActor @escaping (AnyObject) -> Void
    ) {
        self.walletService = walletService
        self.saveStatus = saveStatus
        self.dismissService = dismissService
        configure(transaction: transaction)
    }

    func add(transaction: CoinTransaction) {
        if let transaction = transaction as? RichMessageTransaction {
            richTransactions[transaction.transactionId] = transaction
        } else {
            originalTransaction = transaction
        }

        saveStatuses()
    }

    func remove(transaction: CoinTransaction) {
        if let transaction = transaction as? RichMessageTransaction {
            richTransactions.removeValue(forKey: transaction.transactionId)
        } else if transaction.transactionId == originalTransaction?.transactionId {
            originalTransaction = nil
        }

        if isEmpty {
            dismissService(self)
        } else {
            saveStatuses()
        }
    }

    func forceUpdate(transaction: CoinTransaction) async {
        subscription?.cancel()

        oldPendingAttempts = .zero
        status = .notInitiated
        saveStatuses()

        await updateStatus()

        subscription = Task { [weak self] in
            while await self?.observationIteration() == true {
                try Task.checkCancellation()
            }
        }
        .eraseToAnyCancellable()
    }

}

extension TxStatusService {
    fileprivate enum StatusState {
        case new
        case old
        case registered
        case final
    }

    fileprivate var isEmpty: Bool {
        richTransactions.isEmpty && originalTransaction == nil
    }

    fileprivate var statusState: StatusState {
        switch status {
        case .inconsistent, .failed, .success:
            return .final
        case .registered:
            return .registered
        case .pending, .notInitiated:
            guard
                let sentDate = originalTransaction?.dateValue ?? validRichTransaction?.sentDate
            else { return .old }

            let sentInterval = Date.now.timeIntervalSince1970 - sentDate.timeIntervalSince1970

            let oldTxInterval = TimeInterval(
                walletService.core.newPendingInterval * .init(walletService.core.newPendingAttempts)
            )

            return sentInterval < oldTxInterval
                ? .new
                : .old
        }
    }

    fileprivate var nextUpdateInterval: TimeInterval? {
        switch statusState {
        case .registered:
            walletService.core.registeredInterval
        case .new:
            walletService.core.newPendingInterval
        case .old:
            walletService.core.oldPendingInterval
        case .final:
            nil
        }
    }

    fileprivate var richStatus: TransactionStatus {
        guard
            let transactionDate = txSentDate,
            let messageDate = validRichTransaction?.sentDate
        else { return status }

        let timeDifference = abs(transactionDate.timeIntervalSince(messageDate))
        return timeDifference <= walletService.core.consistencyMaxTime
            ? status
            : .inconsistent(.time)
    }

    fileprivate var validRichTransactionId: String? {
        richTransactions.min { ($0.value.dateValue ?? .now) < ($1.value.dateValue ?? .now) }?.key
    }

    fileprivate var validRichTransaction: RichMessageTransaction? {
        validRichTransactionId.flatMap { richTransactions[$0] }
    }

    fileprivate var dubbedRichTransactions: [RichMessageTransaction] {
        guard let validRichTransactionId = validRichTransactionId else { return .init() }
        return richTransactions.values.filter { $0.transactionId != validRichTransactionId }
    }

    fileprivate func updateStatus() async {
        guard let transaction = originalTransaction ?? validRichTransaction else { return }
        let info = await walletService.core.statusInfoFor(transaction: transaction)
        // The result of a cancelled request says nothing about the transaction
        guard !Task.isCancelled else { return }
        txSentDate = info.sentDate
        isLastAttemptChecked = info.isChecked

        switch info.status {
        case .pending:
            status =
                oldPendingAttempts < walletService.core.oldPendingAttempts || !info.isChecked
                ? info.status
                : .failed
        case .success, .failed, .inconsistent, .registered, .notInitiated:
            status = info.status
        }

        saveStatuses()
    }

    fileprivate func configure(transaction: CoinTransaction) {
        add(transaction: transaction)

        subscription = Task { [weak self] in
            while await self?.observationIteration() == true {
                try Task.checkCancellation()
            }
        }.eraseToAnyCancellable()
    }

    fileprivate func saveStatuses() {
        if let originalTransaction {
            saveStatus(originalTransaction.objectID, status)
        }

        if let validRichTransaction {
            saveStatus(validRichTransaction.objectID, richStatus)
        }

        for tx in dubbedRichTransactions {
            saveStatus(tx.objectID, .inconsistent(.duplicate))
        }
    }

    /// Returns `false` if it's the last iteration. Otherwise it's `true`.
    fileprivate func observationIteration() async -> Bool {
        await updateStatus()

        switch statusState {
        case .new, .registered:
            break
        case .old:
            // The transaction can't be called failed only because nodes don't answer
            guard isLastAttemptChecked else { break }
            oldPendingAttempts += 1
        case .final:
            return false
        }

        guard let interval = nextUpdateInterval else { return false }
        try? await Task.sleep(interval: interval)
        return true
    }
}
