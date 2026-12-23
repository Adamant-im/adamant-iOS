//
//  LocalizationTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

@testable import Adamant

final class LocalizationTests: XCTestCase {
    private var savedLanguage: String?

    override func setUp() {
        super.setUp()
        savedLanguage = UserDefaults.standard.string(forKey: StoreKey.language.language)
    }

    override func tearDown() {
        UserDefaults.standard.set(savedLanguage, forKey: StoreKey.language.language)
        super.tearDown()
    }

    func test_languages_haveOwnTranslation() {
        let key = "AccountTab.Row.Language"

        let translations = Language.all.filter { $0 != .auto }.map {
            set(language: $0)
            return String.localized(key)
        }

        XCTAssertFalse(translations.contains(key))
        XCTAssertEqual(Set(translations).count, translations.count)
    }

    func test_plurals_useLanguageOfApp() {
        set(language: .en)
        XCTAssertEqual(String.adamant.dogeTransaction.senders(2), "2 senders")

        set(language: .ru)
        XCTAssertEqual(String.adamant.dogeTransaction.senders(2), "2 отправителя")
        XCTAssertEqual(String.adamant.dogeTransaction.senders(5), "5 отправителей")

        set(language: .ar)
        XCTAssertEqual(String.adamant.dogeTransaction.senders(3), "3 مرسلين")
        XCTAssertEqual(String.adamant.dogeTransaction.senders(11), "11 مرسلاً")
    }

    func test_dates_useLanguageOfApp() {
        let date = Date(timeIntervalSince1970: 1_600_000_000)

        set(language: .de)
        XCTAssertTrue(date.humanizedDay(useTimeFormat: false).contains("2020"))
        XCTAssertTrue(date.humanizedDateTimeFull().contains("September"))

        set(language: .fr)
        XCTAssertTrue(date.humanizedDateTimeFull().contains("septembre"))
    }

    func test_autoLanguage_usesSystemLocale() {
        set(language: .auto)
        XCTAssertEqual(String.locale().identifier, Locale.current.identifier)
    }

    private func set(language: Language) {
        UserDefaults.standard.set(language.rawValue, forKey: StoreKey.language.language)
    }
}
