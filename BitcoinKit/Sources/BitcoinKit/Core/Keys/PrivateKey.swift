//
//  PrivateKey.swift
//
//  Copyright © 2018 Kishikawa Katsumi
//  Copyright © 2018 BitcoinKit developers
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
//  THE SOFTWARE.
//

import Foundation

public struct PrivateKey {
    public let data: Data
    public let network: Network
    public let isPublicKeyCompressed: Bool

    public init(data: Data, network: Network = .testnet, isPublicKeyCompressed: Bool = true) {
        self.data = data
        self.network = network
        self.isPublicKeyCompressed = isPublicKeyCompressed
    }

    public func publicKey() -> PublicKey {
        guard let bytes = Crypto.publicKey(privateKey: data, compressed: isPublicKeyCompressed) else {
            // Keys are SHA-256 hashes, the chance to get an invalid one is about 2^-128
            preconditionFailure("Invalid private key")
        }

        return PublicKey(bytes: bytes, network: network)
    }

    public func toWIF() -> String {
        var payload = Data([network.privatekey]) + data
        if isPublicKeyCompressed {
            // Add extra byte 0x01 in the end.
            payload += Int8(1)
        }
        let checksum = Crypto.sha256sha256(payload).prefix(4)
        return Base58.encode(payload + checksum)
    }

    public func sign(_ tx: Transaction, utxoToSign: UnspentTransaction, hashType: SighashType, inputIndex: Int = 0) -> Data {
        let sighash: Data = tx.signatureHash(for: utxoToSign.output, inputIndex: inputIndex, hashType: hashType)
        return try! Crypto.sign(sighash, privateKey: self)
    }
}

extension PrivateKey: Equatable {
    public static func == (lhs: PrivateKey, rhs: PrivateKey) -> Bool {
        return lhs.network == rhs.network && lhs.data == rhs.data
    }
}

extension PrivateKey: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Doesn't contain the key, so it can't get into logs by accident. Use `toWIF()` to export it
    public var description: String { "PrivateKey(\(network.name))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}
