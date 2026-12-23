//
//  AdamantSecureStorage.swift
//
//
//  Created by Stanislav Jelezoglo on 02.08.2024.
//

import Foundation

/// Works with a key that is created by the Secure Enclave and never leaves it
public struct AdamantSecureStorage: SecureStorageProtocol {
    private let tag = Data("com.adamant.keys.id".utf8)
    private let algorithm = SecKeyAlgorithm.eciesEncryptionCofactorX963SHA256AESGCM

    public init() {}

    public func loadPrivateKey() throws -> SecKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: tag,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecReturnRef as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        switch status {
        case errSecSuccess:
            return (item as! SecKey)
        case errSecItemNotFound:
            return nil
        default:
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }

    public func createPrivateKey() throws -> SecKey {
        let access = try call {
            SecAccessControlCreateWithFlags(
                kCFAllocatorDefault,
                kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
                .privateKeyUsage,
                &$0
            )
        }

        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: true,
                kSecAttrApplicationTag as String: tag,
                kSecAttrAccessControl as String: access
            ]
        ]

        return try call { SecKeyCreateRandomKey(attributes as CFDictionary, &$0) }
    }

    public func encrypt(data: Data, privateKey: SecKey) throws -> Data {
        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(errSecInvalidKeyRef))
        }

        return try call { SecKeyCreateEncryptedData(publicKey, algorithm, data as CFData, &$0) } as Data
    }

    public func decrypt(data: Data, privateKey: SecKey) throws -> Data {
        try call { SecKeyCreateDecryptedData(privateKey, algorithm, data as CFData, &$0) } as Data
    }
}

/// Turns errors of the Security framework into Swift errors
private func call<T>(_ action: (inout Unmanaged<CFError>?) -> T?) throws -> T {
    var error: Unmanaged<CFError>?
    if let result = action(&error) { return result }
    throw error?.takeRetainedValue() ?? NSError(domain: NSOSStatusErrorDomain, code: Int(errSecInternalError))
}
