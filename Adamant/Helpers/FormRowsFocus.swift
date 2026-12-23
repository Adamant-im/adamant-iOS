//
//  FormRowsFocus.swift
//  Adamant
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import Eureka
import UIKit

/// The system fills a focused cell with the tint color, and the dark text on it can't be read.
/// A cell is focused after a tap on Mac and on iPad with a keyboard.
@MainActor
func setupFocusOfFormRows() {
    setupFocus(of: LabelRow.self)
    setupFocus(of: ButtonRow.self)
    setupFocus(of: SwitchRow.self)
    setupFocus(of: AlertLabelRow.self)
    setupFocus(of: BalanceRow.self)
    setupFocus(of: DoubleDetailsRow.self)
}

@MainActor
private func setupFocus<FormRow: RowType>(of _: FormRow.Type) where FormRow: BaseRow {
    FormRow.defaultCellSetup = { cell, _ in
        cell.focusStyle = .custom
        cell.focusEffect = UIFocusHaloEffect()
    }
}
