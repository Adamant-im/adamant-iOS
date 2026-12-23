//
//  AdamantUtilities.swift
//  Adamant
//
//  Created by Anokhov Pavel on 08.01.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import CommonKit
import Foundation
import SafariServices

extension AdamantUtilities {
    // MARK: Application version
    static let applicationVersion: String = {
        if let infoDictionary = Bundle.main.infoDictionary,
            let version = infoDictionary["CFBundleShortVersionString"] as? String,
            let build = infoDictionary["CFBundleVersion"] as? String
        {
            return "\(version) (\(build))"
        }

        return ""
    }()

    // MARK: Device model
    static var deviceModelCode: String {
        isMacOS
            ? macModelCode
            : phoneModelCode
    }

    // MARK: Device info
    @MainActor
    static let deviceInfo: String = {
        [
            "Model": deviceModelCode,
            "System name": UIDevice.current.systemName,
            "System version": UIDevice.current.systemVersion,
            "App version": AdamantUtilities.applicationVersion
        ]
        .map { "\($0): \($1)" }
        .joined(separator: "\n")
    }()
}

// MARK: - Validating Addresses and Passphrases
extension AdamantUtilities {
    static let addressRegexString = "^U([0-9]{6,20})$"
    static let passphraseRegexString = "^([a-z]* ){11}([a-z]*)$"
    static let passphraseRegex = try! NSRegularExpression(pattern: passphraseRegexString, options: [])
    static let addressRegex = try! NSRegularExpression(pattern: addressRegexString, options: [])

    enum AddressValidationResult {
        case valid
        case system
        case invalid
    }

    /// Rules are simple:
    ///
    /// - Leading uppercase U
    /// - From 6 to 20 numbers
    /// - No leading or trailing whitespaces
    /// - System addresses are allowed. Enum is AdamantContacts.systemAddresses
    static func validateAdamantAddress(address: String) -> AddressValidationResult {
        if validate(string: address, with: addressRegex) {
            return .valid
        } else if AdamantContacts.systemAddresses.contains(address) {
            return .system
        } else {
            return .invalid
        }
    }

    /// Rules are simple:
    ///
    /// - No leading and/or trailing whitespaces
    /// - No UPPERCASE letters
    /// - No numbers
    /// - No -$%èçïäł- caracters
    /// - 12 words, splitted by a single whitespace
    /// - a-z

    static func validateAdamantPassphrase(_ passphrase: String) -> Bool {
        validateAdamantPassphrase(passphrase: passphrase)
    }

    static func validateAdamantPassphrase(passphrase: String) -> Bool {
        guard validate(string: passphrase, with: passphraseRegex) else {
            return false
        }

        for word in passphrase.split(separator: " ") {
            if !WordList.english.contains(word) {
                return false
            }
        }

        return true
    }

    private static func validate(string: String, with regex: NSRegularExpression) -> Bool {
        let range = NSRange(string.startIndex..., in: string)

        // `$` also matches before a trailing line break
        return regex.firstMatch(in: string, range: range)?.range == range
    }
}

// MARK: - Email deeplink
extension AdamantUtilities {
    @MainActor
    static func openEmailApp(recipient: String, subject: String?, body: String?) {
        guard var urlComponents = URLComponents(string: "mailto:\(recipient)") else { return }

        urlComponents.queryItems = [
            .init(name: "subject", value: subject),
            .init(name: "body", value: body)
        ]

        urlComponents.url.map { UIApplication.shared.open($0) }
    }
}

extension AdamantUtilities {
    fileprivate static var phoneModelCode: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let modelCode = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { ptr in
                String.init(validatingUTF8: ptr)
            }
        }
        return modelCode ?? "Unknown"
    }

    fileprivate static var macModelCode: String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)

        var modelIdentifier: [CChar] = Array(repeating: 0, count: size)
        sysctlbyname("hw.model", &modelIdentifier, &size, nil, 0)

        return String(cString: modelIdentifier)
    }
}
