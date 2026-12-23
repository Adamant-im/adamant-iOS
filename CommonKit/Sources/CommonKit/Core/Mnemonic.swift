//
//  Mnemonic.swift
//  Adamant
//
//  Created by Anokhov Pavel on 25/05/2019.
//  Copyright © 2019 Adamant. All rights reserved.
//

import CommonCrypto
import Foundation

public enum Mnemonic {
    private static let iterations: UInt32 = 2048
    private static let seedLength = 64

    // MARK: - Passphrase seeds

    public static func seed(passphrase: String, salt: String = "mnemonic") -> [UInt8]? {
        let password = passphrase.decomposedStringWithCompatibilityMapping
        let salt = Array(salt.decomposedStringWithCompatibilityMapping.utf8)
        var seed = [UInt8](repeating: .zero, count: seedLength)

        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            password,
            password.utf8.count,
            salt,
            salt.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA512),
            iterations,
            &seed,
            seedLength
        )

        return status == kCCSuccess ? seed : nil
    }

    public static func seed(mnemonic m: [String], passphrase: String = "") -> [UInt8]? {
        let mnemonic = m.joined(separator: " ")
        let salt = ("mnemonic" + passphrase)

        return seed(passphrase: mnemonic, salt: salt)
    }
}
