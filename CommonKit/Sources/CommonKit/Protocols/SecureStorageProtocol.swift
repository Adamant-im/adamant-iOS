//
//  SecureStorageProtocol.swift
//
//
//  Created by Stanislav Jelezoglo on 05.08.2024.
//

import Foundation

public protocol SecureStorageProtocol {
    /// - Returns: `nil` if the key isn't created yet
    /// - Throws: if the key can't be read now, for example before the first unlock of the device
    func loadPrivateKey() throws -> SecKey?
    func createPrivateKey() throws -> SecKey
    func encrypt(data: Data, privateKey: SecKey) throws -> Data
    func decrypt(data: Data, privateKey: SecKey) throws -> Data
}
