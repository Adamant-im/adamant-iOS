//
//  RIPEMD160.swift
//  BitcoinKit
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import Foundation

/// RIPEMD-160, the only hash function of Bitcoin addresses that system frameworks don't have.
/// Specification: https://homes.esat.kuleuven.be/~bosselae/ripemd160.html
enum RIPEMD160 {
    private struct Line {
        let words: [Int]
        let shifts: [UInt32]
        let constants: [UInt32]
        /// Numbers of the functions for each of 5 rounds
        let functions: [Int]
    }

    private static let blockSize = 64

    private static let left = Line(
        words: [
            0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
            7, 4, 13, 1, 10, 6, 15, 3, 12, 0, 9, 5, 2, 14, 11, 8,
            3, 10, 14, 4, 9, 15, 8, 1, 2, 7, 0, 6, 13, 11, 5, 12,
            1, 9, 11, 10, 0, 8, 12, 4, 13, 3, 7, 15, 14, 5, 6, 2,
            4, 0, 5, 9, 7, 12, 2, 10, 14, 1, 3, 8, 11, 6, 15, 13
        ],
        shifts: [
            11, 14, 15, 12, 5, 8, 7, 9, 11, 13, 14, 15, 6, 7, 9, 8,
            7, 6, 8, 13, 11, 9, 7, 15, 7, 12, 15, 9, 11, 7, 13, 12,
            11, 13, 6, 7, 14, 9, 13, 15, 14, 8, 13, 6, 5, 12, 7, 5,
            11, 12, 14, 15, 14, 15, 9, 8, 9, 14, 5, 6, 8, 6, 5, 12,
            9, 15, 5, 11, 6, 8, 13, 12, 5, 12, 13, 14, 11, 8, 5, 6
        ],
        constants: [0x0000_0000, 0x5a82_7999, 0x6ed9_eba1, 0x8f1b_bcdc, 0xa953_fd4e],
        functions: [0, 1, 2, 3, 4]
    )

    private static let right = Line(
        words: [
            5, 14, 7, 0, 9, 2, 11, 4, 13, 6, 15, 8, 1, 10, 3, 12,
            6, 11, 3, 7, 0, 13, 5, 10, 14, 15, 8, 12, 4, 9, 1, 2,
            15, 5, 1, 3, 7, 14, 6, 9, 11, 8, 12, 2, 10, 0, 4, 13,
            8, 6, 4, 1, 3, 11, 15, 0, 5, 12, 2, 13, 9, 7, 10, 14,
            12, 15, 10, 4, 1, 5, 8, 7, 6, 2, 13, 14, 0, 3, 9, 11
        ],
        shifts: [
            8, 9, 9, 11, 13, 15, 15, 5, 7, 7, 8, 11, 14, 14, 12, 6,
            9, 13, 15, 7, 12, 8, 9, 11, 7, 7, 12, 7, 6, 15, 13, 11,
            9, 7, 15, 11, 8, 6, 6, 14, 12, 13, 5, 14, 13, 13, 7, 5,
            15, 5, 8, 11, 14, 14, 6, 14, 6, 9, 12, 9, 12, 5, 15, 8,
            8, 5, 12, 9, 12, 5, 14, 6, 8, 13, 6, 5, 15, 13, 11, 11
        ],
        constants: [0x50a2_8be6, 0x5c4d_d124, 0x6d70_3ef3, 0x7a6d_76e9, 0x0000_0000],
        functions: [4, 3, 2, 1, 0]
    )

    static func hash(_ message: Data) -> Data {
        var state: [UInt32] = [0x6745_2301, 0xefcd_ab89, 0x98ba_dcfe, 0x1032_5476, 0xc3d2_e1f0]
        let bytes = padded(message)

        for start in stride(from: .zero, to: bytes.count, by: blockSize) {
            let block = (0..<16).map { word(in: bytes, at: start + $0 * 4) }
            let left = process(left, block: block, state: state)
            let right = process(right, block: block, state: state)

            state = (0..<5).map { index -> UInt32 in
                let sum: UInt32 = state[(index + 1) % 5] &+ left[(index + 2) % 5]
                return sum &+ right[(index + 3) % 5]
            }
        }

        return Data(state.flatMap(littleEndianBytes))
    }

    private static func padded(_ message: Data) -> [UInt8] {
        var bytes = Array(message)
        let bitCount = UInt64(bytes.count) * 8

        bytes.append(0x80)
        let lengthSize = MemoryLayout<UInt64>.size
        let zeros = (2 * blockSize - lengthSize - bytes.count % blockSize) % blockSize
        bytes.append(contentsOf: [UInt8](repeating: .zero, count: zeros))
        bytes.append(contentsOf: littleEndianBytes(bitCount))

        return bytes
    }

    private static func littleEndianBytes<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
        withUnsafeBytes(of: value.littleEndian) { Array($0) }
    }

    private static func word(in bytes: [UInt8], at index: Int) -> UInt32 {
        var word: UInt32 = .zero
        for offset in (0..<4).reversed() {
            word = word << 8 | UInt32(bytes[index + offset])
        }
        return word
    }

    private static func process(_ line: Line, block: [UInt32], state: [UInt32]) -> [UInt32] {
        var (a, b, c, d, e) = (state[0], state[1], state[2], state[3], state[4])

        for step in 0..<80 {
            let round = step / 16
            var sum: UInt32 = a &+ function(line.functions[round], b, c, d)
            sum = sum &+ block[line.words[step]] &+ line.constants[round]
            let next = rotated(sum, by: line.shifts[step]) &+ e
            (a, b, c, d, e) = (e, next, b, rotated(c, by: 10), d)
        }

        return [a, b, c, d, e]
    }

    private static func function(_ number: Int, _ x: UInt32, _ y: UInt32, _ z: UInt32) -> UInt32 {
        switch number {
        case 0: x ^ y ^ z
        case 1: (x & y) | (~x & z)
        case 2: (x | ~y) ^ z
        case 3: (x & z) | (y & ~z)
        default: x ^ (y | ~z)
        }
    }

    private static func rotated(_ value: UInt32, by count: UInt32) -> UInt32 {
        value << count | value >> (32 - count)
    }
}
