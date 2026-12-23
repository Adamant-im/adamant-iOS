//
//  MarkdownParser+Extension.swift
//  CommonKit
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import MarkdownKit
import UIKit

/// Messages come from other people and stay in the blockchain forever.
/// A long or specially crafted text must not freeze the app, so what we format and draw is limited.
/// The limits affect only the display: the stored message is not changed.
public enum MessageDisplayLimits {
    /// Longer texts are shown without formatting. The time to find markdown grows faster than the text.
    public static let formattedLength = 4_000
    /// A text for one or two lines: a chat list, a reply
    public static let previewLength = 300
    public static let length = 20_000
    public static let lines = 500
}

extension MarkdownParser {
    /// Use it for a text of a message
    public func parseMessage(_ text: String) -> NSMutableAttributedString {
        let text = text.limited(
            length: MessageDisplayLimits.length,
            lines: MessageDisplayLimits.lines
        )

        guard text.utf16.count <= MessageDisplayLimits.formattedLength else {
            return .init(string: text, attributes: [.font: font, .foregroundColor: color])
        }

        return .init(attributedString: parse(text))
    }

    /// Use it for a short description of a message
    public func parsePreview(_ text: String) -> NSMutableAttributedString {
        parseMessage(text.limited(length: MessageDisplayLimits.previewLength))
    }
}

extension String {
    /// Counts unicode scalars, because one character may consist of thousands of them
    public func limited(length: Int, lines: Int = .max) -> String {
        let scalars = unicodeScalars
        var linesCount = 1
        var scalarsCount = 0
        var end = scalars.startIndex

        while end != scalars.endIndex {
            if CharacterSet.newlines.contains(scalars[end]) { linesCount += 1 }
            guard scalarsCount < length, linesCount <= lines else {
                return String(scalars[..<end]) + "…"
            }

            scalarsCount += 1
            scalars.formIndex(after: &end)
        }

        return self
    }
}
