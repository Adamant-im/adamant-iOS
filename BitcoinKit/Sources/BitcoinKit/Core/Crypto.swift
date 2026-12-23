//
//  Crypto.swift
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

import CryptoKit
import Foundation
import secp256k1

public enum Crypto {
    public static func sha1(_ data: Data) -> Data {
        Data(Insecure.SHA1.hash(data: data))
    }

    public static func sha256(_ data: Data) -> Data {
        Data(CryptoKit.SHA256.hash(data: data))
    }

    public static func sha256sha256(_ data: Data) -> Data {
        sha256(sha256(data))
    }

    public static func ripemd160(_ data: Data) -> Data {
        RIPEMD160.hash(data)
    }

    public static func sha256ripemd160(_ data: Data) -> Data {
        ripemd160(sha256(data))
    }

    /// - Returns: `nil` if the key is not a valid secp256k1 private key: zero, too large or not 32 bytes long
    public static func publicKey(privateKey: Data, compressed: Bool) -> Data? {
        guard privateKey.count == 32 else { return nil }

        return withContext { context in
            var publicKey = secp256k1_pubkey()
            guard secp256k1_ec_pubkey_create(context, &publicKey, Array(privateKey)) == 1 else { return nil }

            var length = compressed ? 33 : 65
            var bytes = [UInt8](repeating: 0, count: length)
            let flags = compressed ? SECP256K1_EC_COMPRESSED : SECP256K1_EC_UNCOMPRESSED

            guard secp256k1_ec_pubkey_serialize(context, &bytes, &length, &publicKey, UInt32(flags)) == 1 else {
                return nil
            }

            return Data(bytes.prefix(length))
        }
    }

    /// - Parameter data: 32 bytes of the message hash
    /// - Returns: DER-encoded signature with a low S value
    public static func sign(_ data: Data, privateKey: PrivateKey) throws -> Data {
        guard data.count == 32, privateKey.data.count == 32 else { throw CryptoError.signFailed }

        return try withContext { context in
            var signature = secp256k1_ecdsa_signature()

            guard secp256k1_ecdsa_sign(context, &signature, Array(data), Array(privateKey.data), nil, nil) == 1 else {
                throw CryptoError.signFailed
            }

            var normalized = secp256k1_ecdsa_signature()
            _ = secp256k1_ecdsa_signature_normalize(context, &normalized, &signature)

            var length = 72
            var der = [UInt8](repeating: 0, count: length)

            guard secp256k1_ecdsa_signature_serialize_der(context, &der, &length, &normalized) == 1 else {
                throw CryptoError.noEnoughSpace
            }

            return Data(der.prefix(length))
        }
    }

    public static func verifySignature(_ signature: Data, message: Data, publicKey: Data) throws -> Bool {
        guard message.count == 32 else { return false }

        return try withContext { context in
            var parsedSignature = secp256k1_ecdsa_signature()

            guard secp256k1_ecdsa_signature_parse_der(context, &parsedSignature, Array(signature), signature.count) == 1 else {
                throw CryptoError.signatureParseFailed
            }

            var parsedKey = secp256k1_pubkey()

            guard secp256k1_ec_pubkey_parse(context, &parsedKey, Array(publicKey), publicKey.count) == 1 else {
                throw CryptoError.publicKeyParseFailed
            }

            return secp256k1_ecdsa_verify(context, &parsedSignature, Array(message), &parsedKey) == 1
        }
    }

    public static func verifySigData(for tx: Transaction, inputIndex: Int, utxo: TransactionOutput, sigData: Data, pubKeyData: Data) throws -> Bool {
        // Hash type is one byte tacked on to the end of the signature. So the signature shouldn't be empty.
        guard !sigData.isEmpty else {
            throw ScriptMachineError.error("SigData is empty.")
        }
        // Extract hash type from the last byte of the signature.
        let hashType = SighashType(sigData.last!)
        // Strip that last byte to have a pure signature.
        let signature = sigData.dropLast()

        let sighash: Data = tx.signatureHash(for: utxo, inputIndex: inputIndex, hashType: hashType)

        return try Crypto.verifySignature(signature, message: sighash, publicKey: pubKeyData)
    }
}

extension Crypto {
    private static func withContext<T>(_ action: (OpaquePointer) throws -> T) rethrows -> T {
        // Returns null only when there is no memory left
        // swiftlint:disable:next force_unwrapping
        let context = secp256k1_context_create(UInt32(SECP256K1_CONTEXT_NONE))!
        defer { secp256k1_context_destroy(context) }

        // Protects the private key from side-channel attacks
        var seed = SymmetricKey(size: .bits256).withUnsafeBytes { Array($0) }
        _ = secp256k1_context_randomize(context, &seed)

        return try action(context)
    }
}

public enum CryptoError: Error {
    case signFailed
    case noEnoughSpace
    case signatureParseFailed
    case publicKeyParseFailed
}
