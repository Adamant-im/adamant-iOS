//
//  KeychainStore.swift
//  Adamant
//
//  Created by Anokhov Pavel on 02.03.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import CryptoKit
import Foundation
@preconcurrency import KeychainAccess
import RNCryptor

/// Values are encrypted with a random key. The key is created on the first launch
/// and encrypted with a key of the Secure Enclave, so the data can't be read on another device.
public final class KeychainStore: SecureStore, @unchecked Sendable {
    // MARK: - Properties

    /// Never change the service: the released app keeps its data there
    private static let keychain = Keychain(service: "J2L77FMN46.im.adamant.messenger")
        .accessibility(.afterFirstUnlockThisDeviceOnly)

    private let secureStorage: SecureStorageProtocol
    private let keychainStoreIdAlias = "com.adamant.messenger.id"
    private let lock = NSLock()
    private var loadedPassword: String?

    public init(secureStorage: SecureStorageProtocol) {
        self.secureStorage = secureStorage
        clearIfNeeded()
    }

    // MARK: - SecureStore

    public func get<T: Decodable>(_ key: String) -> T? {
        guard let data = getValue(key) else { return nil }

        guard !(T.self == String.self) else {
            return String(data: data, encoding: .utf8) as? T
        }

        return try? JSONDecoder().decode(T.self, from: data)
    }

    public func set<T: Encodable>(_ value: T, for key: String) {
        if let string = value as? String,
            let data = string.data(using: .utf8)
        {
            setValue(data, for: key)
            return
        }

        guard let data = try? JSONEncoder().encode(value) else { return }
        setValue(data, for: key)
    }

    public func remove(_ key: String) {
        try? Self.keychain.remove(key)
    }
}

extension KeychainStore {
    /// The Keychain can't be read before the first unlock of the device, so a failure isn't final
    fileprivate var password: String? {
        lock.withLock {
            if loadedPassword == nil {
                loadedPassword = try? loadPassword()
            }
            return loadedPassword
        }
    }

    fileprivate func loadPassword() throws -> String {
        let savedKey = try Self.keychain.getData(keychainStoreIdAlias)
        let privateKey = try secureStorage.loadPrivateKey()

        if let savedKey, let privateKey {
            return try secureStorage.decrypt(data: savedKey, privateKey: privateKey).base64EncodedString()
        }

        // The data is restored from a backup of another device, where the key of the Secure Enclave stays
        if savedKey != nil {
            try Self.keychain.removeAll()
        }

        let newKey = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        let encryptedKey = try secureStorage.encrypt(
            data: newKey,
            privateKey: privateKey ?? secureStorage.createPrivateKey()
        )

        try Self.keychain.set(encryptedKey, key: keychainStoreIdAlias)
        return newKey.base64EncodedString()
    }

    /// The Keychain keeps its data when the app is deleted. A new install starts from scratch.
    fileprivate func clearIfNeeded() {
        guard let userDefaults = UserDefaults(suiteName: sharedGroup),
            !userDefaults.bool(forKey: firstRun)
        else { return }

        // Before the first unlock of the device settings look empty too, but that isn't a new install
        do {
            _ = try Self.keychain.getData(keychainStoreIdAlias)
        } catch {
            return
        }

        userDefaults.set(true, forKey: firstRun)
        purgeStore()
    }

    fileprivate func getValue(_ key: String) -> Data? {
        guard let password, let data = try? Self.keychain.getData(key) else { return nil }
        return try? RNCryptor.decrypt(data: data, withPassword: password)
    }

    fileprivate func setValue(_ value: Data, for key: String) {
        guard let password else { return }
        try? Self.keychain.set(RNCryptor.encrypt(data: value, withPassword: password), key: key)
    }

    fileprivate func purgeStore() {
        try? Self.keychain.removeAll()
        // The first versions of the app kept data here
        try? Keychain(service: "im.adamant").removeAll()
        NotificationCenter.default.post(name: Notification.Name.SecureStore.SecureStorePurged, object: self)
    }
}

private let firstRun = "app.firstRun"
private let sharedGroup = "group.adamant.adamant-messenger"
