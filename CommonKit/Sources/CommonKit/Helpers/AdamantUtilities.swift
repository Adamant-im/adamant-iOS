//
//  AdamantUtilities.swift
//  Adamant
//
//  Created by Anokhov Pavel on 25/05/2019.
//  Copyright © 2019 Adamant. All rights reserved.
//

import Foundation
import os

public enum AdamantUtilities {
    public enum Git {}

    public static let admCurrencyExponent: Int = -8

    // MARK: - Dates

    public static func encodeAdamant(date: Date) -> TimeInterval {
        return date.timeIntervalSince1970 - magicAdamantTimeInterval
    }

    public static func decodeAdamant(timestamp: TimeInterval) -> Date {
        return Date(timeIntervalSince1970: timestamp + magicAdamantTimeInterval)
    }

    public static let magicAdamantTimeInterval: TimeInterval = {
        // JS handles moth as 0-based number, swift handles month as 1-based number.
        let components = DateComponents(
            calendar: Calendar(identifier: .gregorian),
            timeZone: TimeZone(abbreviation: "UTC"),
            year: 2017,
            month: 9,
            day: 2,
            hour: 17
        )
        return components.date!.timeIntervalSince1970
    }()

    // MARK: - JSON

    public static func JSONStringify(value: AnyObject, prettyPrinted: Bool = false) -> String {
        let options = prettyPrinted ? JSONSerialization.WritingOptions.prettyPrinted : []

        if JSONSerialization.isValidJSONObject(value) {
            if let data = try? JSONSerialization.data(withJSONObject: value, options: options) {
                if let string = String(data: data, encoding: .utf8) {
                    return string
                }
            }
        }

        return ""
    }

    /// Address generation algorithm:
    ///  https://github.com/Adamant-im/adamant/wiki/Generating-ADAMANT-account-and-key-pair#3-a-users-adm-wallet-address-is-generated-from-the-publickeys-sha-256-hash
    public static func generateAddress(publicKey: String) -> String {
        let publicKeyHashBytes = publicKey.hexBytes().sha256()
        let number = publicKeyHashBytes.prefix(MemoryLayout<UInt64>.size)
            .reversed()
            .reduce(UInt64.zero) { $0 << 8 | UInt64($1) }
        return "U\(number)"
    }

    /// Checks that the public key is well-formed and that the address is derived from it.
    ///
    /// Nodes are not trusted: a node that returns someone else's key for an address would be able to read
    /// messages sent to that address. Check a key before it's saved or used for encryption.
    public static func isPublicKey(_ publicKey: String, ownedBy address: String) -> Bool {
        publicKey.utf8.count == publicKeyHexLength
            && publicKey.utf8.allSatisfy(\.isHexDigit)
            && generateAddress(publicKey: publicKey) == address
    }

    public static func consoleLog(_ args: String..., separator: String = " ") {
        let message = args.joined(separator: separator)
        os_log("adamant-console-log %{public}@", message)
    }
}

private let publicKeyHexLength = 64

extension UTF8.CodeUnit {
    fileprivate var isHexDigit: Bool {
        switch self {
        case UInt8(ascii: "0")...UInt8(ascii: "9"),
            UInt8(ascii: "a")...UInt8(ascii: "f"),
            UInt8(ascii: "A")...UInt8(ascii: "F"):
            true
        default:
            false
        }
    }
}

extension AdamantUtilities.Git {
    public static let commitHash = Bundle.module.url(
        forResource: "GitData",
        withExtension: "plist"
    ).flatMap { NSDictionary(contentsOf: $0)?.value(forKey: "CommitHash") as? String }
}
