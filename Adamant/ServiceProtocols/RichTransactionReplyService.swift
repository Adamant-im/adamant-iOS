//
//  RichTransactionReplyService.swift
//  Adamant
//
//  Created by Stanislav Jelezoglo on 10.04.2023.
//  Copyright © 2023 Adamant. All rights reserved.
//

import Foundation

@MainActor
protocol RichTransactionReplyService: AnyObject, Sendable {
    func startObserving()
}
