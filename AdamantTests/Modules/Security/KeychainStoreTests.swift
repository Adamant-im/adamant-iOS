//
//  KeychainStoreTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import Security
import XCTest

final class KeychainStoreTests: XCTestCase {
    private let key = "KeychainStoreTests"
    private var sut: KeychainStore!

    override func setUp() {
        super.setUp()
        sut = KeychainStore(secureStorage: AdamantSecureStorage())
    }

    override func tearDown() {
        sut.remove(key)
        sut = nil
        super.tearDown()
    }

    func test_value_isReadAfterRestart() throws {
        sut.set("secret value", for: key)
        let value: String? = KeychainStore(secureStorage: AdamantSecureStorage()).get(key)
        XCTAssertEqual(value, "secret value")
    }

    func test_codableValue_isReadAfterRestart() throws {
        sut.set(["U1", "U2"], for: key)
        let value: [String]? = KeychainStore(secureStorage: AdamantSecureStorage()).get(key)
        XCTAssertEqual(value, ["U1", "U2"])
    }

    func test_remove() {
        sut.set("secret value", for: key)
        sut.remove(key)
        let value: String? = sut.get(key)
        XCTAssertNil(value)
    }

    func test_savedData_isEncryptedAndStaysOnDevice() throws {
        sut.set("secret value", for: key)
        let item = try XCTUnwrap(savedItem())

        let data = try XCTUnwrap(item[kSecValueData as String] as? Data)
        XCTAssertNil(data.range(of: Data("secret value".utf8)))
        XCTAssertEqual(
            item[kSecAttrAccessible as String] as? String,
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String
        )
    }

    func test_brokenData_isIgnored() throws {
        sut.set("secret value", for: key)
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData: Data("broken".utf8)] as CFDictionary)
        XCTAssertEqual(status, errSecSuccess)

        let value: String? = sut.get(key)
        XCTAssertNil(value)
    }
}

extension KeychainStoreTests {
    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            // Another service means that everyone has to log in again
            kSecAttrService as String: "J2L77FMN46.im.adamant.messenger",
            kSecAttrAccount as String: key
        ]
    }

    private func savedItem() -> [String: Any]? {
        var item: CFTypeRef?
        let query = query.merging([kSecReturnData as String: true, kSecReturnAttributes as String: true]) { $1 }
        SecItemCopyMatching(query as CFDictionary, &item)
        return item as? [String: Any]
    }
}
