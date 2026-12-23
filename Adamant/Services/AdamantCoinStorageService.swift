//
//  AdamantCoinStorageService.swift
//  Adamant
//
//  Created by Stanislav Jelezoglo on 26.09.2023.
//  Copyright © 2023 Adamant. All rights reserved.
//

import Combine
import CommonKit
import CoreData
import Foundation

final class AdamantCoinStorageService: NSObject, CoinStorageService {

    // MARK: Proprieties

    private let blockchainType: String
    private let coinId: String
    private let coreDataStack: CoreDataStack
    private lazy var transactionController = getTransactionController()
    private var subscriptions = Set<AnyCancellable>()

    @ObservableValue private var transactions: [TransactionDetails] = []

    var transactionsPublisher: any Observable<[TransactionDetails]> {
        $transactions
    }

    // MARK: Init

    init(coinId: String, coreDataStack: CoreDataStack, blockchainType: String) {
        self.coinId = coinId
        self.coreDataStack = coreDataStack
        self.blockchainType = blockchainType
        super.init()

        DispatchQueue.onMainThreadSyncSafe {
            try? transactionController.performFetch()
            transactions = transactionController.fetchedObjects ?? []
            setupObserver()
        }
    }

    func append(_ transaction: TransactionDetails) {
        append([transaction])
    }

    func append(_ transactions: [TransactionDetails]) {
        DispatchQueue.onMainThreadSyncSafe { save(transactions) }
    }

    func updateStatus(for transactionId: String, status: TransactionStatus?) {
        DispatchQueue.onMainThreadSyncSafe { saveStatus(status, for: transactionId) }
    }

    func clear() {
        DispatchQueue.onMainThreadSyncSafe { transactions = [] }
    }
}

/// Wallets call the storage from background threads, but the main context can be used only on the main one
@MainActor
extension AdamantCoinStorageService {
    fileprivate func save(_ transactions: [TransactionDetails]) {
        let context = coreDataStack.container.viewContext
        context.mergePolicy = NSMergePolicy(merge: NSMergePolicyType.mergeByPropertyObjectTrumpMergePolicyType)

        var savedIds = Set(self.transactions.map { $0.txId })

        transactions.forEach { transaction in
            guard savedIds.insert(transaction.txId).inserted else { return }

            let coinTransaction = CoinTransaction(context: context)
            coinTransaction.amount = NSDecimalNumber(decimal: transaction.amountValue ?? 0)
            coinTransaction.date = (transaction.dateValue ?? Date()) as NSDate
            coinTransaction.recipientId = transaction.recipientAddress
            coinTransaction.senderId = transaction.senderAddress
            coinTransaction.isOutgoing = transaction.isOutgoing
            coinTransaction.coinId = coinId
            coinTransaction.transactionId = transaction.txId
            coinTransaction.transactionStatus = transaction.transactionStatus
            coinTransaction.blockchainType = blockchainType
            coinTransaction.fee = NSDecimalNumber(decimal: transaction.feeValue ?? 0)
            coinTransaction.nonceRaw = transaction.nonceRaw
        }

        try? context.save()
    }

    fileprivate func saveStatus(_ status: TransactionStatus?, for transactionId: String) {
        let context = coreDataStack.container.viewContext

        guard
            let transaction = getTransactionFromDB(
                id: transactionId,
                context: context
            )
        else { return }

        transaction.transactionStatus = status
        try? context.save()
    }
}

extension AdamantCoinStorageService {
    fileprivate func setupObserver() {
        NotificationCenter.default.publisher(
            for: .NSManagedObjectContextObjectsDidChange,
            object: coreDataStack.container.viewContext
        )
        .sink { [weak self] notification in
            let changes = notification.managedObjectContextChanges(of: CoinTransaction.self)

            let inserted: [TransactionDetails] = (changes.inserted ?? []).filter { $0.coinId == self?.coinId }

            if !inserted.isEmpty {
                self?.transactions.append(contentsOf: inserted)
            }

            if let updated = changes.updated, !updated.isEmpty {
                self?.replaceTransactions(with: updated)
            }
        }
        .store(in: &subscriptions)
    }

    fileprivate func replaceTransactions(with updated: Set<CoinTransaction>) {
        let updatedTransactions = Dictionary(
            updated.filter { $0.coinId == coinId }.map { ($0.txId, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        guard !updatedTransactions.isEmpty else { return }

        // Subscribers are notified once for all changes
        transactions = transactions.map { updatedTransactions[$0.txId] ?? $0 }
    }

    fileprivate func getTransactionController() -> NSFetchedResultsController<CoinTransaction> {
        let request: NSFetchRequest<CoinTransaction> = NSFetchRequest(
            entityName: CoinTransaction.entityCoinName
        )
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "coinId = %@", coinId)
        ])
        request.sortDescriptors = [
            NSSortDescriptor(key: "date", ascending: true),
            NSSortDescriptor(key: "transactionId", ascending: true)
        ]

        return NSFetchedResultsController(
            fetchRequest: request,
            managedObjectContext: coreDataStack.container.viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
    }

    /// Search transaction in local storage
    ///
    /// - Parameter id: Transacton ID
    /// - Returns: Transaction, if found
    fileprivate func getTransactionFromDB(id: String, context: NSManagedObjectContext) -> CoinTransaction? {
        let request = NSFetchRequest<CoinTransaction>(entityName: CoinTransaction.entityCoinName)
        request.predicate = NSPredicate(format: "transactionId == %@ AND coinId == %@", id, coinId)
        request.fetchLimit = 1

        do {
            let result = try context.fetch(request)
            return result.first
        } catch {
            return nil
        }
    }
}

struct ManagedObjectContextChanges<Object: NSManagedObject> {
    var updated: Set<Object>?
    var inserted: Set<Object>?
    var deleted: Set<Object>?
}

extension Notification {
    func managedObjectContextChanges<Object: NSManagedObject>(of type: Object.Type) -> ManagedObjectContextChanges<Object> {
        return ManagedObjectContextChanges<Object>(
            updated: objects(forKey: NSUpdatedObjectsKey),
            inserted: objects(forKey: NSInsertedObjectsKey),
            deleted: objects(forKey: NSDeletedObjectsKey)
        )
    }

    private func objects<Object: NSManagedObject>(forKey key: String) -> Set<Object>? {
        guard let userInfo = userInfo else {
            assertionFailure()
            return nil
        }
        let objects = (userInfo[key] as? Set<NSManagedObject>) ?? []
        return Set(objects.compactMap { $0 as? Object })
    }
}
