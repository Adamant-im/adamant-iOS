//
//  UIWindowScene+Extension.swift
//  CommonKit
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import UIKit

@available(iOSApplicationExtension, unavailable)
extension UIWindowScene {
    /// The scene a user works with now. The app has one window, but the system may replace its scene.
    @MainActor
    public static var active: UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }

    /// Size of the app window. It's smaller than the screen on Mac and on iPad with Stage Manager.
    @MainActor
    public static var activeWindowSize: CGSize {
        active?.coordinateSpace.bounds.size ?? UIScreen.main.bounds.size
    }
}
