//
//  MyLittlePinpad+adamant.swift
//  Adamant
//
//  Created by Anokhov Pavel on 07.03.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import Foundation
import MyLittlePinpad
import UIKit

extension String.adamant {
    enum pinpad {
        static var createPin: String {
            String.localized("Pinpad.EnterNewPin", comment: "Pinpad: Ask user to create new pin")
        }
        static var reenterPin: String {
            String.localized("Pinpad.ReenterPin", comment: "Pinpad: Ask user to repeat new pin")
        }
        static func tooManyAttempts(delay: TimeInterval) -> String {
            let formatter = DateComponentsFormatter()
            formatter.unitsStyle = .full
            formatter.allowedUnits = [.hour, .minute]
            formatter.calendar?.locale = .init(identifier: Bundle.main.preferredLocalizations.first ?? "en")

            return String.localizedStringWithFormat(
                .localized("Pinpad.TooManyAttempts", comment: "Pinpad: Several wrong pins were entered. %@ for time, e.g. '5 minutes'"),
                // The last minute is shown as a whole one
                formatter.string(from: (delay / 60).rounded(.up) * 60) ?? .empty
            )
        }
    }
}

extension PinpadBiometryButtonType {
    var localAuthType: BiometryType {
        switch self {
        case .hidden:
            return .none

        case .faceID:
            return .faceID

        case .touchID:
            return .touchID
        }
    }
}

extension BiometryType {
    var pinpadButtonType: PinpadBiometryButtonType {
        switch self {
        case .none:
            return .hidden

        case .faceID:
            return .faceID

        case .touchID:
            return .touchID
        }
    }
}

extension PinpadViewController {
    static func adamantPinpad(biometryButton: PinpadBiometryButtonType) -> PinpadViewController {
        let pinpad = PinpadViewController.instantiateFromResourceNib()

        pinpad.bordersColor = UIColor.adamant.secondary
        pinpad.setColor(UIColor.adamant.primary, for: .normal)
        pinpad.buttonsHighlightedColor = UIColor.adamant.pinpadHighlightButton
        pinpad.buttonsFont = UIFont.adamantPrimary(ofSize: pinpad.buttonsFont.pointSize, weight: .light)

        pinpad.placeholdersSize = 15

        if pinpad.view.frame.height > 600 {
            pinpad.buttonsSize = 75
            pinpad.buttonsSpacing = 20
            pinpad.placeholderViewHeight = 50
        } else {  // iPhone 5
            pinpad.buttonsSize = 70
            pinpad.buttonsSpacing = 15
            pinpad.placeholderViewHeight = 25
            pinpad.bottomSpacing = 24
            pinpad.pinpadToCancelSpacing = 14
        }

        pinpad.placeholderActiveColor = UIColor.adamant.pinpadHighlightButton
        pinpad.biometryButtonType = biometryButton
        pinpad.cancelButton.setTitle(String.adamant.alert.cancel, for: .normal)
        pinpad.pinDigits = 6

        return pinpad
    }

    /// - Parameter delay: seconds until the next attempt
    func showWrongPin(delay: TimeInterval) {
        clearPin()
        playWrongPinAnimation()

        guard delay > .zero else { return }
        commentLabel.text = .adamant.pinpad.tooManyAttempts(delay: delay)
        commentLabel.adjustsFontSizeToFitWidth = true
        commentLabel.isHidden = false
    }
}
