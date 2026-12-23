//
//  KeyboardObservingViewController.swift
//  Adamant
//
//  Created by Andrey Golubenko on 10.04.2023.
//  Copyright © 2023 Adamant. All rights reserved.
//

import Combine
import UIKit

open class KeyboardObservingViewController: UIViewController {
    private var subscription: AnyCancellable?
    private var keyboardFrame: CGRect = .zero

    open override func viewDidLoad() {
        super.viewDidLoad()
        subscription = makeKeyboardSubscription()
    }

    open override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        additionalSafeAreaInsets.bottom = getAdditionalBottomInset(keyboardFrame: keyboardFrame)
    }
}

extension KeyboardObservingViewController {
    fileprivate func getAdditionalBottomInset(keyboardFrame: CGRect) -> CGFloat {
        let keyboardFrameInView = view.convert(keyboardFrame, from: nil)

        let safeAreaFrame = view.safeAreaLayoutGuide.layoutFrame.insetBy(
            dx: .zero,
            dy: -additionalSafeAreaInsets.bottom
        )

        return safeAreaFrame.intersection(keyboardFrameInView).height
    }

    fileprivate func makeKeyboardSubscription() -> AnyCancellable {
        NotificationCenter.default
            .publisher(for: UIResponder.keyboardWillChangeFrameNotification)
            .compactMap(KeyboardFrameChange.init)
            .sink { [weak self] change in
                // UIKit always sends it on the main thread
                MainActor.assumeIsolated { self?.onKeyboardFrameChange(change) }
            }
    }

    fileprivate func onKeyboardFrameChange(_ change: KeyboardFrameChange) {
        keyboardFrame = change.frame

        UIView.animate(
            withDuration: change.animationDuration,
            delay: .zero,
            options: change.animationCurve,
            animations: { [weak self] in
                self?.view.setNeedsLayout()
                self?.view.layoutIfNeeded()
            },
            completion: nil
        )
    }
}

private struct KeyboardFrameChange: Sendable {
    let frame: CGRect
    let animationDuration: TimeInterval
    let animationCurve: UIView.AnimationOptions

    init?(_ notification: Notification) {
        guard
            let userInfo = notification.userInfo,
            let frame = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
        else { return nil }

        self.frame = frame
        animationDuration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? .zero
        animationCurve =
            (userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt)
            .map { .init(rawValue: $0) } ?? .curveEaseInOut
    }
}
