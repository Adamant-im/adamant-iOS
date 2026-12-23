//
//  LanguageService.swift
//  Adamant
//
//  Created by Stanislav Jelezoglo on 10.01.2024.
//  Copyright © 2024 Adamant. All rights reserved.
//

import CommonKit
import Foundation

final class LanguageStorageService: LanguageStorageProtocol {
    func getLanguage() -> Language {
        .current
    }

    func setLanguage(_ language: Language) {
        UserDefaults.standard.set(language.rawValue, forKey: StoreKey.language.language)
        NotificationCenter.default.post(name: .LanguageStorageService.languageUpdated, object: nil)
    }
}
