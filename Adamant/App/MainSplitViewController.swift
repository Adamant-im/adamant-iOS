//
//  MainSplitViewController.swift
//  Adamant
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import UIKit

/// Remembers the width of the primary column
final class MainSplitViewController: UISplitViewController {
    private let storageKey: UserDefaultsKey

    init(storageKey: UserDefaultsKey) {
        self.storageKey = storageKey
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        preferredDisplayMode = .oneBesideSecondary

        let storedFraction = UserDefaults.standard.object(forKey: storageKey.rawValue) as? Double
        preferredPrimaryColumnWidthFraction =
            storedFraction.flatMap { widthFractions.contains($0) ? $0 : nil }
            ?? defaultWidthFraction
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        guard view.bounds.width > .zero else { return }

        let minimumWidth = max(view.bounds.width * widthFractions.lowerBound, minimumPrimaryWidth)
        let maximumWidth = max(view.bounds.width * widthFractions.upperBound, minimumWidth)
        if minimumPrimaryColumnWidth != minimumWidth { minimumPrimaryColumnWidth = minimumWidth }
        if maximumPrimaryColumnWidth != maximumWidth { maximumPrimaryColumnWidth = maximumWidth }

        guard !isCollapsed else { return }
        UserDefaults.standard.set(primaryColumnWidth / view.bounds.width, forKey: storageKey.rawValue)
    }
}

private let widthFractions: ClosedRange<Double> = 0.1666...0.75
private let defaultWidthFraction: Double = 0.3334
private let minimumPrimaryWidth: CGFloat = 400
