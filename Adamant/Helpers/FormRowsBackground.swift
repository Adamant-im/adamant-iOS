//
//  FormRowsBackground.swift
//  Adamant
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import Eureka
import UIKit

/// The system fills a selected cell without its own color with the tint color, and the text on it can't be read.
/// It happens on Mac and on iPad with a keyboard. A cell with its own color is just gray when it's selected.
@MainActor
func setupBackgroundOfFormRows() {
    setupBackground(of: LabelRow.self)
    setupBackground(of: ButtonRow.self)
    setupBackground(of: SwitchRow.self)
    setupBackground(of: AlertLabelRow.self)
    setupBackground(of: BalanceRow.self)
    setupBackground(of: DoubleDetailsRow.self)
    setupBackground(of: NodeRow.self)
}

@MainActor
private func setupBackground<FormRow: RowType>(of _: FormRow.Type) where FormRow: BaseRow {
    FormRow.defaultCellSetup = { cell, _ in
        cell.backgroundColor = .adamant.cellColor
    }
}
