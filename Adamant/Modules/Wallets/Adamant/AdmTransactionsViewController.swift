//
//  AdmTransactionsViewController.swift
//  Adamant
//
//  Created by Anton Boyarkin on 26/06/2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import CommonKit
@preconcurrency import CoreData
import UIKit

final class AdmTransactionsViewController: TransactionsListViewControllerBase {
    // MARK: - Dependencies

    let accountService: AccountService
    let transfersProvider: TransfersProvider
    let chatsProvider: ChatsProvider
    let stack: CoreDataStack
    let addressBookService: AddressBookService

    // MARK: - Properties

    var controller: NSFetchedResultsController<TransferTransaction>?

    /*
     In SplitViewController on iPhones, viewController can still present in memory, but not on screen.
     In this cases not visible viewController will still mark messages isUnread = false
     */
    /// ViewController currently is ontop of the screen.
    private var isOnTop = false
    private let transactionsPerRequest = 100

    // MARK: - Lifecycle

    init(
        accountService: AccountService,
        transfersProvider: TransfersProvider,
        chatsProvider: ChatsProvider,
        dialogService: DialogService,
        stack: CoreDataStack,
        screensFactory: ScreensFactory,
        addressBookService: AddressBookService,
        walletService: WalletService,
        reachabilityMonitor: ReachabilityMonitor
    ) {
        self.accountService = accountService
        self.transfersProvider = transfersProvider
        self.chatsProvider = chatsProvider
        self.stack = stack
        self.addressBookService = addressBookService

        super.init(
            walletService: walletService,
            dialogService: dialogService,
            reachabilityMonitor: reachabilityMonitor,
            screensFactory: screensFactory
        )
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        if accountService.account != nil {
            reloadData()
        }

        setupObserver()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isOnTop = true
        markTransfersAsRead()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        isOnTop = false
    }

    // MARK: - Overrides

    @MainActor
    override func reloadData() {
        Task {
            controller = await transfersProvider.transfersController()

            do {
                try controller?.performFetch()
                let transactions: [SimpleTransactionDetails] =
                    controller?.fetchedObjects?.compactMap {
                        getTransactionDetails(by: $0)
                    } ?? []

                update(transactions)
            } catch {
                dialogService.showError(withMessage: "Failed to get transactions. Please, report a bug", supportEmail: true, error: error)
                controller = nil
            }
        }
    }

    @MainActor
    override func handleRefresh() {
        guard reachabilityMonitor.connection else {
            finishLoading()
            dialogService.showError(
                withMessage: .adamant.sharedErrors.networkError,
                supportEmail: false,
                error: nil
            )
            return
        }
        Task {
            self.isBusy = true
            self.emptyLabel.isHidden = true

            let result = await self.transfersProvider.update()
            finishLoading()

            switch result {
            case .success:
                tableView.reloadData()
                emptyLabel.isHidden = transactions.count > .zero

            case .failure(let error):
                dialogService.showRichError(error: error)

            case nil:
                break
            }
        }.stored(in: taskManager)
    }

    override func loadData(silent: Bool) {
        guard !isBusy, let address = accountService.account?.address else {
            return
        }

        isBusy = true
        emptyLabel.isHidden = true

        Task { @MainActor in
            do {
                let count = try await transfersProvider.getTransactions(
                    forAccount: address,
                    type: .send,
                    offset: transfersProvider.offsetTransactions,
                    limit: transactionsPerRequest,
                    orderByTime: true
                )

                if count > 0 {
                    await transfersProvider.updateOffsetTransactions(
                        transfersProvider.offsetTransactions + transactionsPerRequest
                    )
                }

                isNeedToLoadMoore = count >= transactionsPerRequest
                emptyLabel.isHidden = transactions.count > .zero
            } catch {
                emptyLabel.isHidden = transactions.count > .zero

                if !silent {
                    dialogService.showRichError(error: error)
                    emptyLabel.isHidden = true
                }
            }

            emptyLabel.isHidden = !transactions.isEmpty
            finishLoading()
        }.stored(in: taskManager)
    }

    private func markTransfersAsRead() {
        let privateContext = NSManagedObjectContext(concurrencyType: .privateQueueConcurrencyType)
        privateContext.parent = self.stack.container.viewContext

        let request = NSFetchRequest<TransferTransaction>(entityName: TransferTransaction.entityName)
        request.predicate = NSPredicate(format: "isUnread == true")
        request.sortDescriptors = [NSSortDescriptor(key: "transactionId", ascending: false)]

        if let result = try? privateContext.fetch(request) {
            result.forEach { $0.isUnread = false }

            if privateContext.hasChanges {
                try? privateContext.save()
            }
        }
    }

    func getTransactionDetails(by transaction: TransferTransaction) -> SimpleTransactionDetails {
        let partnerId =
            (transaction.isOutgoing
                ? transaction.recipientId
                : transaction.senderId) ?? ""

        var simple = SimpleTransactionDetails(transaction)
        simple.partnerName = getPartnerName(for: partnerId, tx: transaction)
        return simple
    }

    func getPartnerName(
        for partnerId: String,
        tx: TransferTransaction
    ) -> String? {
        var partnerName = addressBookService.getName(for: partnerId)

        if let address = accountService.account?.address,
            partnerId == address
        {
            partnerName = String.adamant.transactionDetails.yourAddress
        }

        return partnerName ?? tx.partnerName
    }

    // MARK: - UITableView

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let transaction = transactions[safe: indexPath.row] else { return }

        let controller = screensFactory.makeAdmTransactionDetails()
        controller.adamantTransaction = transaction
        controller.comment = transaction.comment
        controller.showToChat = transaction.showToChat ?? false

        if let address = accountService.account?.address {
            let partnerName = transaction.partnerName

            if address == transaction.senderAddress {
                controller.senderName = String.adamant.transactionDetails.yourAddress
            } else {
                controller.senderName = partnerName
            }

            if address == transaction.recipientAddress {
                controller.recipientName = String.adamant.transactionDetails.yourAddress
            } else {
                controller.recipientName = partnerName
            }
        }

        navigationController?.pushViewController(controller, animated: true)
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard let transaction = transactions[safe: indexPath.row],
            transaction.showToChat == true,
            let chatroom = transaction.chatRoom
        else {
            return nil
        }

        let toChat = UIContextualAction(style: .normal, title: "") { [weak self] (_, _, _) in
            guard
                let self = self,
                let account = accountService.account
            else { return }

            let vc = screensFactory.makeChat()
            vc.hidesBottomBarWhenPushed = true
            vc.viewModel.setup(
                account: account,
                chatroom: chatroom,
                messageIdToShow: nil
            )

            if let nav = self.navigationController {
                nav.pushViewController(vc, animated: true)
            } else {
                vc.modalPresentationStyle = .overFullScreen
                present(vc, animated: true)
            }
        }

        toChat.image = .asset(named: "chats_tab")
        toChat.backgroundColor = UIColor.adamant.primary
        return UISwipeActionsConfiguration(actions: [toChat])
    }
}

extension AdmTransactionsViewController {
    fileprivate func setupObserver() {
        NotificationCenter.default.publisher(
            for: .NSManagedObjectContextObjectsDidChange,
            object: stack.container.viewContext
        )
        .sink { [weak self] notification in
            guard let self = self else { return }

            let changes = notification.managedObjectContextChanges(of: TransferTransaction.self)

            if let inserted = changes.inserted, !inserted.isEmpty {
                let maped: [SimpleTransactionDetails] = inserted.map {
                    self.getTransactionDetails(by: $0)
                }

                var transactions = self.transactions
                transactions.append(contentsOf: maped)
                self.update(transactions)
            }

            if let updated = changes.updated, !updated.isEmpty {
                updated.forEach { transaction in
                    guard
                        let index = self.transactions.firstIndex(where: {
                            $0.txId == transaction.txId
                        })
                    else { return }
                    var transactions: [SimpleTransactionDetails] = self.transactions
                    transactions[index] = self.getTransactionDetails(by: transaction)
                    self.update(transactions)
                }
            }
        }
        .store(in: &subscriptions)
    }
}
