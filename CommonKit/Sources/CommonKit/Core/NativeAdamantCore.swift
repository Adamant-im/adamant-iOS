//
//  NativeAdamantCore.swift
//  Adamant
//
//  Created by Anton Boyarkin on 26/07/2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import CryptoSwift
import Foundation

/*
 * Native Adamanat Core
 * Decoding and Encoding for messages and values
 */

public final class NativeAdamantCore: AdamantCore {
    // MARK: - Messages

    public func encodeMessage(_ message: String, recipientPublicKey publicKey: String, privateKey privateKeyHex: String) -> (message: String, nonce: String)? {
        let message = message.bytes
        let recipientKey = publicKey.hexBytes()
        let privateKey = privateKeyHex.hexBytes()

        guard let publicKey = Crypto.ed2Curve.publicKey(recipientKey) else {
            print("FAIL to create ed2curve publick key from SHA256")
            return nil
        }

        guard let secretKey = Crypto.ed2Curve.privateKey(privateKey) else {
            print("FAIL to create ed2curve secret key from SHA256")
            return nil
        }

        guard let encrypted = Crypto.box.seal(message: message, recipientPublicKey: publicKey, senderSecretKey: secretKey) else {
            print("FAIL to encrypt")
            return nil
        }

        let encryptedMessage = encrypted.authenticatedCipherText.hexString()
        let nonce = encrypted.nonce.hexString()

        return (message: encryptedMessage, nonce: nonce)
    }

    public func decodeMessage(rawMessage: String, rawNonce: String, senderPublicKey senderKeyHex: String, privateKey privateKeyHex: String) -> String? {
        let message = rawMessage.hexBytes()
        let nonce = rawNonce.hexBytes()
        let senderKey = senderKeyHex.hexBytes()
        let privateKey = privateKeyHex.hexBytes()

        guard let publicKey = Crypto.ed2Curve.publicKey(senderKey) else {
            print("FAIL to create ed2curve publick key from SHA256")
            return nil
        }

        guard let secretKey = Crypto.ed2Curve.privateKey(privateKey) else {
            print("FAIL to create ed2curve secret key from SHA256")
            return nil
        }

        guard let decrepted = Crypto.box.open(authenticatedCipherText: message, senderPublicKey: publicKey, recipientSecretKey: secretKey, nonce: nonce) else {
            print("FAIL to decrypt")
            return nil
        }

        return decrepted.utf8String
    }

    public func sign(transaction: SignableTransaction, senderId: String, keypair: Keypair) -> String? {
        let privateKey = keypair.privateKey.hexBytes()
        let hash = transaction.bytes.sha256()

        guard let signature = Crypto.sign.signature(message: hash, secretKey: privateKey) else {
            print("FAIL to sign of transaction")
            return nil
        }

        return signature.hexString()
    }

    public func encodeData(
        _ data: Data,
        recipientPublicKey publicKey: String,
        privateKey privateKeyHex: String
    ) -> (data: Data, nonce: String)? {
        let message: [UInt8] = Array(data)
        let recipientKey: [UInt8] = publicKey.hexBytes()
        let privateKey: [UInt8] = privateKeyHex.hexBytes()

        guard let publicKey = Crypto.ed2Curve.publicKey(recipientKey) else {
            print("FAIL to create ed2curve publick key from SHA256")
            return nil
        }

        guard let secretKey = Crypto.ed2Curve.privateKey(privateKey) else {
            print("FAIL to create ed2curve secret key from SHA256")
            return nil
        }

        guard let encrypted = Crypto.box.seal(message: message, recipientPublicKey: publicKey, senderSecretKey: secretKey) else {
            print("FAIL to encrypt")
            return nil
        }

        let encryptedData = encrypted.authenticatedCipherText.toData()
        let nonce = encrypted.nonce.hexString()

        return (data: encryptedData, nonce: nonce)
    }

    public func decodeData(
        _ data: Data,
        rawNonce: String,
        senderPublicKey senderKeyHex: String,
        privateKey privateKeyHex: String
    ) -> Data? {
        let message: [UInt8] = Array(data)
        let nonce = rawNonce.hexBytes()
        let senderKey = senderKeyHex.hexBytes()
        let privateKey = privateKeyHex.hexBytes()

        guard let publicKey = Crypto.ed2Curve.publicKey(senderKey) else {
            print("FAIL to create ed2curve publick key from SHA256")
            return nil
        }

        guard let secretKey = Crypto.ed2Curve.privateKey(privateKey) else {
            print("FAIL to create ed2curve secret key from SHA256")
            return nil
        }

        guard let decrepted = Crypto.box.open(authenticatedCipherText: message, senderPublicKey: publicKey, recipientSecretKey: secretKey, nonce: nonce) else {
            print("FAIL to decrypt")
            return nil
        }

        return decrepted.toData()
    }
    // MARK: - Values

    public func encodeValue(_ value: [String: Any], privateKey privateKeyHex: String) -> (message: String, nonce: String)? {
        let data = ["payload": value]

        let padded: String =
            String.random(length: Int(arc4random_uniform(10)), alphabet: "abcdefghijklmnopqrstuvwxyz")
            + AdamantUtilities.JSONStringify(value: data as AnyObject)
            + String.random(length: Int(arc4random_uniform(10)), alphabet: "abcdefghijklmnopqrstuvwxyz")

        let message = padded.bytes
        let privateKey = privateKeyHex.hexBytes()
        let hash = privateKey.sha256()

        guard let secretKey = Crypto.ed2Curve.privateKey(hash) else {
            print("FAIL to create ed2curve secret key from SHA256")
            return nil
        }

        guard let encrypted = Crypto.secretBox.seal(message: message, secretKey: secretKey) else {
            print("FAIL to encrypt")
            return nil
        }

        let encryptedMessage = encrypted.authenticatedCipherText.hexString()
        let nonce = encrypted.nonce.hexString()

        return (message: encryptedMessage, nonce: nonce)
    }

    public func decodeValue(rawMessage: String, rawNonce: String, privateKey privateKeyHex: String) -> String? {
        let message = rawMessage.hexBytes()
        let nonce = rawNonce.hexBytes()
        let privateKey = privateKeyHex.hexBytes()
        let hash = privateKey.sha256()

        guard let secretKey = Crypto.ed2Curve.privateKey(hash) else {
            print("FAIL to create ed2curve secret key from SHA256")
            return nil
        }

        guard let decrepted = Crypto.secretBox.open(authenticatedCipherText: message, secretKey: secretKey, nonce: nonce) else {
            print("FAIL to decrypt")
            return nil
        }

        return decrepted.utf8String
    }

    // MARK: - Passphrases

    public func createKeypairFor(passphrase: String, password: String) -> Keypair? {
        guard let hash = createSeedFor(passphrase: passphrase, password: password) else {
            print("Unable create hash from passphrase")
            return nil
        }

        guard let keypair = Crypto.sign.keypair(from: hash) else {
            print("Unable create Keypair from seed")
            return nil
        }

        return Keypair(publicKey: keypair.publicKey.hexString(), privateKey: keypair.privateKey.hexString())
    }

    public func createSeedFor(passphrase: String, password: String) -> [UInt8]? {
        guard let seed = Mnemonic.seed(passphrase: passphrase, salt: "mnemonic\(password)") else {
            print("FAIL to create Seed from passphrase bytes")
            return nil
        }

        return seed.sha256()
    }

    public init() {}
}

// MARK: - String

extension String {
    public func hexBytes() -> [UInt8] {
        let utf8CString = self.utf8CString
        let length = utf8CString.count - 1  // utf8CString includes a null terminator

        var bytes = [UInt8]()
        bytes.reserveCapacity(length / 2)

        for i in stride(from: 0, to: length, by: 2) {
            if let highValue = hexCharToUInt8(utf8CString[i]),
                let lowValue = hexCharToUInt8(utf8CString[i + 1])
            {
                bytes.append((highValue << 4) | lowValue)
            } else {
                bytes.append(0)
            }
        }

        return bytes
    }

    public static func random(length: Int = 32, alphabet: String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789") -> String {
        let upperBound = UInt32(alphabet.count)
        return String(
            (0..<length).map { _ -> Character in
                let index = alphabet.index(alphabet.startIndex, offsetBy: Int(arc4random_uniform(upperBound)))
                return alphabet[index]
            }
        )
    }
}

extension String {
    fileprivate func hexCharToUInt8(_ char: CChar) -> UInt8? {
        switch char {
        case 48...57:  // '0'-'9'
            return UInt8(char - 48)
        case 65...70:  // 'A'-'F'
            return UInt8(char - 55)
        case 97...102:  // 'a'-'f'
            return UInt8(char - 87)
        default:
            return nil
        }
    }
}

// MARK: - Signature
extension Transaction {
    /// Checks that a record in the key-value storage was saved by its owner.
    /// A node can return any value, for example, its own wallet address, but it can't sign the value with someone else's key.
    public func isSignedState(key: String, senderId: String) -> Bool {
        guard type == .state,
            let state = asset.state, state.key == key, state.type == .keyValue,
            self.senderId == senderId, hasValidSenderKey,
            let timestamp = UInt32(exactly: AdamantUtilities.encodeAdamant(date: date))
        else { return false }

        let transaction = NormalizedTransaction(
            type: type,
            amount: amount,
            senderPublicKey: senderPublicKey,
            requesterPublicKey: requesterPublicKey,
            timestamp: UInt64(timestamp),
            recipientId: recipientId,
            asset: asset
        )

        return Crypto.sign.verify(
            message: transaction.bytes.sha256(),
            publicKey: senderPublicKey.hexBytes(),
            signature: signature.hexBytes()
        )
    }
}

// MARK: - Bytes
extension SignableTransaction {

    fileprivate var bytes: [UInt8] {
        return
            typeBytes + timestampBytes + senderPublicKeyBytes + requesterPublicKeyBytes + recipientIdBytes + amountBytes + assetBytes + signatureBytes
            + signSignatureBytes
    }

    fileprivate var typeBytes: [UInt8] {
        return [UInt8(truncatingIfNeeded: type.rawValue)]
    }

    fileprivate var timestampBytes: [UInt8] {
        return ByteBackpacker.pack(UInt32(timestamp), byteOrder: .littleEndian)
    }

    fileprivate var senderPublicKeyBytes: [UInt8] {
        return senderPublicKey.hexBytes()
    }

    fileprivate var requesterPublicKeyBytes: [UInt8] {
        return requesterPublicKey?.hexBytes() ?? []
    }

    fileprivate var recipientIdBytes: [UInt8] {
        guard
            let value = recipientId?.replacingOccurrences(of: "U", with: ""),
            let number = UInt64(value)
        else { return Bytes(count: 8) }
        return ByteBackpacker.pack(number, byteOrder: .bigEndian)
    }

    fileprivate var amountBytes: [UInt8] {
        let value = (self.amount.shiftedToAdamant() as NSDecimalNumber).uint64Value
        let bytes = ByteBackpacker.pack(value, byteOrder: .littleEndian)
        return bytes
    }

    fileprivate var signatureBytes: [UInt8] {
        return []
    }

    fileprivate var signSignatureBytes: [UInt8] {
        return []
    }

    fileprivate var assetBytes: [UInt8] {
        switch type {
        case .chatMessage:
            guard let msg = asset.chat?.message, let own = asset.chat?.ownMessage, let type = asset.chat?.type else { return [] }

            return msg.hexBytes() + own.hexBytes() + ByteBackpacker.pack(UInt32(truncatingIfNeeded: type.rawValue), byteOrder: .littleEndian)

        case .state:
            guard let key = asset.state?.key, let value = asset.state?.value, let type = asset.state?.type else { return [] }

            return value.bytes + key.bytes + ByteBackpacker.pack(UInt32(truncatingIfNeeded: type.rawValue), byteOrder: .littleEndian)

        case .vote:
            guard
                let votes = asset.votes?.votes
            else { return [] }

            var bytes = [UInt8]()
            for vote in votes {
                bytes += vote.bytes
            }

            return bytes

        default:
            return []
        }
    }
}
