//
//  Language.swift
//  Adamant
//
//  Created by Stanislav Jelezoglo on 10.01.2024.
//  Copyright © 2024 Adamant. All rights reserved.
//

import Foundation

extension Notification.Name {
    public struct LanguageStorageService {
        public static let languageUpdated = Notification.Name("adamant.language.languageUpdated")
    }
}

public enum Language: String, Sendable {
    case auto
    case en
    case ru
    case de
    case es
    case fr
    case zh
    case ja
    case ar

    public static let all: [Language] = [.auto, .en, .ru, .de, .es, .fr, .zh, .ja, .ar]

    /// The language chosen in the app settings
    public static var current: Language {
        UserDefaults.standard.string(forKey: StoreKey.language.language)
            .flatMap { .init(rawValue: $0) } ?? .auto
    }

    public var name: String {
        switch self {
        case .auto: .localized("Language.Auto", comment: "Account tab: Language auto")
        case .en: "English"
        case .ru: "Русский"
        case .de: "Deutsch"
        case .es: "Español"
        case .fr: "Français"
        case .zh: "中文"
        case .ja: "日本語"
        case .ar: "العربية"
        }
    }

    public var locale: Locale {
        switch self {
        case .auto: .current
        case .en: .init(identifier: "en_US")
        case .ru: .init(identifier: "ru_RU")
        case .de: .init(identifier: "de_DE")
        case .es: .init(identifier: "es_ES")
        case .fr: .init(identifier: "fr_FR")
        case .zh: .init(identifier: "zh_CN")
        case .ja: .init(identifier: "ja_JP")
        // The region with Western digits, the same as in amounts and addresses
        case .ar: .init(identifier: "ar_AE")
        }
    }
}
