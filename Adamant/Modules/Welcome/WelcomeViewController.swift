//
//  WelcomeViewController.swift
//  Adamant
//
//  Created by Andrey Golubenko on 08.04.2023.
//  Copyright © 2023 Adamant. All rights reserved.
//

import CommonKit
import UIKit

@MainActor
func WelcomeViewController() -> UIViewController {
    let controller = UIViewController(
        nibName: "WelcomeViewController",
        bundle: nil
    )
    controller.view.backgroundColor = .adamant.secondBackgroundColor
    return controller
}
