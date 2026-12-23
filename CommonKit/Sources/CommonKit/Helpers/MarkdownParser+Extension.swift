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
    /// Use it to create a parser for texts of other people: messages, comments, notifications.
    /// Don't use the initializer for them, because the default link element crashes on some texts.
    public static func forMessages(
        font: UIFont = MarkdownParser.defaultFont,
        color: UIColor = MarkdownParser.defaultColor,
        enabledElements: EnabledElements = .all,
        customElements: [MarkdownElement] = []
    ) -> MarkdownParser {
        let parser = MarkdownParser(
            font: font,
            color: color,
            enabledElements: enabledElements,
            customElements: customElements
        )

        parser.replaceDefaultElement(parser.link, with: MarkdownSafeLink())
        return parser
    }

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

/// Replaces `MarkdownLink`, which expects that every match has an address in parentheses.
/// But its expression also matches "[a)", and then the app crashes with `NSRangeException`.
/// - ex: [ADAMANT](https://adamant.im)
final class MarkdownSafeLink: MarkdownLink {
    private static let regex = #"\[([^\[\]]{1,500})\]\(([^\s()]{1,2000}(?:\([^\s()]{0,500}\)[^\s()]{0,500})?)\)"#

    override var regex: String {
        Self.regex
    }

    override func match(_ match: NSTextCheckingResult, attributedString: NSMutableAttributedString) {
        let text = NSMutableAttributedString(
            attributedString: attributedString.attributedSubstring(from: match.range(at: 1))
        )
        let link = attributedString.attributedSubstring(from: match.range(at: 2)).string
        let range = NSRange(location: .zero, length: text.length)

        formatText(text, range: range, link: link)
        addAttributes(text, range: range)
        attributedString.replaceCharacters(in: match.range, with: text)
    }
}

extension String {
    /// Use it to show a message as a plain text, for example, in a notification
    public var withoutMarkdown: String {
        MarkdownParser.forMessages().parseMessage(self).string
    }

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
