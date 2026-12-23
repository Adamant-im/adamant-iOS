//
//  UIAlertController+Extension.swift
//
//
//  Created by Andrey Golubenko on 23.08.2023.
//

import UIKit

extension UIAlertController {
    public enum SourceView {
        case view(UIView)
        case barButtonItem(UIBarButtonItem)
    }

    public convenience init(
        title: String?,
        message: String?,
        preferredStyleSafe: UIAlertController.Style,
        source: SourceView?
    ) {
        let style =
            source == nil && UIDevice.current.userInterfaceIdiom == .pad
            ? .alert
            : preferredStyleSafe

        self.init(title: title, message: message, preferredStyle: style)

        switch source {
        case .view(let view):
            popoverPresentationController?.sourceView = view
        case .barButtonItem(let item):
            popoverPresentationController?.barButtonItem = item
        case .none:
            break
        }
    }
}
