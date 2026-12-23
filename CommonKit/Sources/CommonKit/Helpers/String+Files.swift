//
//  String+Files.swift
//  CommonKit
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import Foundation

extension String {
    /// Names and extensions of files come from other people.
    /// A name like "../../Library/Preferences/settings.plist" must not leave the folder where we save the file.
    public var safeFileName: String {
        var name = String.UnicodeScalarView()
        var length = 0

        for scalar in unicodeScalars {
            let scalar = forbiddenScalars.contains(scalar) ? "_" : scalar
            length += UTF8.width(scalar)
            guard length <= maxNameLength else { break }
            name.append(scalar)
        }

        let result = String(name).trimmingCharacters(in: .whitespacesAndNewlines)
        guard result.hasPrefix(".") else { return result.isEmpty ? defaultName : result }
        return "_" + result.dropFirst()
    }

    /// An ID of a file is a part of a file path and of a URL. IPFS uses only letters and digits.
    public var isValidFileID: Bool {
        !isEmpty && utf8.count <= maxNameLength
            && utf8.allSatisfy {
                switch $0 {
                case UInt8(ascii: "a")...UInt8(ascii: "z"),
                    UInt8(ascii: "A")...UInt8(ascii: "Z"),
                    UInt8(ascii: "0")...UInt8(ascii: "9"),
                    UInt8(ascii: "-"), UInt8(ascii: "_"):
                    true
                default:
                    false
                }
            }
    }
}

/// A name with an extension must be shorter than 255 bytes
private let maxNameLength = 120
private let defaultName = "file"

/// Control characters can hide the real extension, for example, when they change the direction of a text.
/// Joiners are allowed, because emoji and some languages use them.
private let forbiddenScalars = CharacterSet(charactersIn: "/\\:")
    .union(.controlCharacters)
    .union(.newlines)
    .subtracting(CharacterSet(charactersIn: "\u{200C}\u{200D}"))
