//
//  ScriptChunkHelper.swift
//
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

public enum ScriptChunkError: Error {
    case error(String)
}

public struct ScriptChunkHelper {
    // If encoding is -1, then the most compact will be chosen.
    // Valid values: -1, 0, 1, 2, 4.
    // Returns nil if preferredLengthEncoding can't be used for data, or data is nil or too big.
    public static func scriptData(for data: Data, preferredLengthEncoding: Int) -> Data? {
        var scriptData: Data = Data()

        if data.count < OpCode.OP_PUSHDATA1 && preferredLengthEncoding <= 0 {
            // do nothing
            scriptData += UInt8(data.count)
        } else if data.count <= (0xff) && (preferredLengthEncoding == -1 || preferredLengthEncoding == 1) {
            scriptData += OpCode.OP_PUSHDATA1
            scriptData += UInt8(data.count)
        } else if data.count <= (0xffff) && (preferredLengthEncoding == -1 || preferredLengthEncoding == 2) {
            scriptData += OpCode.OP_PUSHDATA2
            scriptData += UInt16(data.count)
        } else if UInt64(data.count) <= 0xffff_ffff && (preferredLengthEncoding == -1 || preferredLengthEncoding == 4) {
            scriptData += OpCode.OP_PUSHDATA4
            scriptData += UInt64(data.count)
        } else {
            // Invalid preferredLength encoding or data size is too big.
            return nil
        }
        scriptData += data
        return scriptData
    }

    public static func parseChunk(from scriptData: Data, offset: Int) throws -> ScriptChunk {
        // Data should fit at least one opcode.
        guard scriptData.count > offset else {
            throw ScriptChunkError.error("Parse ScriptChunk failed. Offset is out of range.")
        }

        let opcode: UInt8 = scriptData[offset]

        if opcode > OpCode.OP_PUSHDATA4 {
            // simple opcode
            let range = offset..<offset + MemoryLayout.size(ofValue: opcode)
            return OpcodeChunk(scriptData: scriptData, range: range)
        } else {
            // push data
            return try parseDataChunk(from: scriptData, offset: offset, opcode: opcode)
        }
    }

    private static func parseDataChunk(from scriptData: Data, offset: Int, opcode: UInt8) throws -> DataChunk {
        // for range
        let count: Int = scriptData.count
        let chunkLength: Int

        switch opcode {
        case 0..<OpCode.OP_PUSHDATA1.value:
            let dataLength = opcode
            chunkLength = MemoryLayout.size(ofValue: opcode) + Int(dataLength)
        case OpCode.OP_PUSHDATA1.value:
            guard let dataLength = readLength(from: scriptData, offset: offset, as: UInt8.self) else {
                throw ScriptChunkError.error("Parse DataChunk failed. OP_PUSHDATA1 error")
            }
            chunkLength = MemoryLayout.size(ofValue: opcode) + MemoryLayout.size(ofValue: dataLength) + Int(dataLength)
        case OpCode.OP_PUSHDATA2.value:
            guard let dataLength = readLength(from: scriptData, offset: offset, as: UInt16.self) else {
                throw ScriptChunkError.error("Parse DataChunk failed.  OP_PUSHDATA2 error")
            }
            chunkLength = MemoryLayout.size(ofValue: opcode) + MemoryLayout.size(ofValue: dataLength) + Int(dataLength)
        case OpCode.OP_PUSHDATA4.value:
            guard let dataLength = readLength(from: scriptData, offset: offset, as: UInt32.self) else {
                throw ScriptChunkError.error("Parse DataChunk failed.  OP_PUSHDATA4 error")
            }
            chunkLength = MemoryLayout.size(ofValue: opcode) + MemoryLayout.size(ofValue: dataLength) + Int(dataLength)
        default:
            // cannot happen because it's opcode
            throw ScriptChunkError.error("Parse DataChunk failed. OP_CODE: \(opcode).")
        }

        guard offset + chunkLength <= count else {
            throw ScriptChunkError.error("Parse DataChunk failed. Push data is out of bounds error.")
        }
        let range: Range<Int> = offset..<offset + chunkLength
        return DataChunk(scriptData: scriptData, range: range)
    }

    /// - Parameter offset: position of the opcode, the length follows it
    private static func readLength<T: FixedWidthInteger>(from scriptData: Data, offset: Int, as type: T.Type) -> T? {
        let start = offset + MemoryLayout<UInt8>.size
        guard start + MemoryLayout<T>.size <= scriptData.count else { return nil }
        return T(littleEndian: scriptData.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: start, as: type) })
    }
}
