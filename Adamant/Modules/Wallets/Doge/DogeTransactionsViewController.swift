//
//  DogeTransactionsViewController.swift
//  Adamant
//
//  Created by Anton Boyarkin on 11/03/2019.
//  Copyright © 2019 Adamant. All rights reserved.
//

import CommonKit
import UIKit

final class DogeTransactionsViewController: TransactionsListViewControllerBase {

    // MARK: - UITableView

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let address = walletService.core.wallet?.address,
            let transaction = transactions[safe: indexPath.row]
        else { return }

        let controller = screensFactory.makeDetailsVC(service: walletService)
        controller.transaction = transaction

        if transaction.senderAddress.caseInsensitiveCompare(address) == .orderedSame {
            controller.senderName = String.adamant.transactionDetails.yourAddress
        }

        if transaction.recipientAddress.caseInsensitiveCompare(address) == .orderedSame {
            controller.recipientName = String.adamant.transactionDetails.yourAddress
        }

        navigationController?.pushViewController(controller, animated: true)
    }
}
