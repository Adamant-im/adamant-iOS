//
//  AdamantAuthentication.swift
//  Adamant
//
//  Created by Anokhov Pavel on 05.03.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import Foundation
import LocalAuthentication

final class AdamantAuthentication: LocalAuthentication {
    var biometryType: BiometryType {
        let context = LAContext()
        var error: NSError?
        let available: Bool

        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            available = true
        } else if let errorCode = error?.code {
            let lockoutCode = LAError.biometryLockout.rawValue

            if errorCode == lockoutCode {
                available = true
            } else {
                available = false
            }
        } else {
            available = false
        }

        if available {
            switch context.biometryType {
            case .none, .opticID:
                return .none

            case .touchID:
                return .touchID

            case .faceID:
                return .faceID
            @unknown default:
                return .none
            }
        } else {
            return .none
        }
    }

    func authorizeUser(reason: String, completion: @escaping (AuthenticationResult) -> Void) {
        LAContext().evaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            localizedReason: reason
        ) { success, error in
            let result: AuthenticationResult =
                switch (success, (error as? LAError)?.code) {
                case (true, _):
                    .success
                // After several failures the system asks for the passcode of the device. Someone else may know it,
                // for example, a family member, so the app asks for its own PIN.
                case (_, .userFallback), (_, .biometryLockout):
                    .fallback
                case (_, .userCancel):
                    .cancel
                default:
                    .failed
                }

            DispatchQueue.main.async { completion(result) }
        }
    }
}
