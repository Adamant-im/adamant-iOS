//
//  Markdown+Adamant.swift
//  Adamant
//
//  Created by Stanislav Jelezoglo on 24.11.2022.
//  Copyright © 2022 Adamant. All rights reserved.
//

import CommonKit
import MarkdownKit
import UIKit

// Regular expressions work with texts from other people. Avoid nested quantifiers:
// the search time may double with every character of a crafted text.

/// Replaces a match with a link
protocol MarkdownAdmLink: MarkdownElement {
    static var expression: NSRegularExpression { get }

    func makeLink(
        _ match: NSTextCheckingResult,
        text: NSAttributedString
    ) -> (text: NSMutableAttributedString, url: URL)?
}

extension MarkdownAdmLink {
    var regex: String {
        Self.expression.pattern
    }

    func regularExpression() throws -> NSRegularExpression {
        Self.expression
    }

    func match(_ match: NSTextCheckingResult, attributedString: NSMutableAttributedString) {
        guard let (text, url) = makeLink(match, text: attributedString) else { return }

        text.addAttributes(
            [
                .link: url,
                .foregroundColor: UIColor.adamant.active,
                .underlineStyle: 0,
                .underlineColor: UIColor.clear
            ],
            range: NSRange(location: .zero, length: text.length)
        )

        attributedString.replaceCharacters(in: match.range, with: text)
    }
}

// MARK: Detect simple ADM address
// - ex: U3716604363012166999
final class MarkdownSimpleAdm: MarkdownAdmLink {
    static let expression = makeExpression("U[0-9]{6,20}")

    func makeLink(
        _ match: NSTextCheckingResult,
        text: NSAttributedString
    ) -> (text: NSMutableAttributedString, url: URL)? {
        let address = NSMutableAttributedString(attributedString: text.attributedSubstring(from: match.range))
        return URL(string: "adm:\(address.string)").map { (address, $0) }
    }
}

// MARK: Detect advanced ADM address
// - ex: [Джону Doe](adm:U9821606738809290000?label=John+Doe&message=Just+say+hello)
final class MarkdownAdvancedAdm: MarkdownAdmLink {
    static let expression = makeExpression(#"\[([^\[\(]{0,200})\]\((adm:(U[0-9]{6,20})[^\s\)]{0,2000})\)"#)

    private let font: UIFont

    init(font: UIFont) {
        self.font = font
    }

    func makeLink(
        _ match: NSTextCheckingResult,
        text: NSAttributedString
    ) -> (text: NSMutableAttributedString, url: URL)? {
        let label = NSMutableAttributedString(attributedString: text.attributedSubstring(from: match.range(at: 1)))
        let link = text.attributedSubstring(from: match.range(at: 2)).string
        let address = text.attributedSubstring(from: match.range(at: 3)).string

        guard
            let url = URL(string: link)
                ?? link.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed).flatMap(URL.init)
        else { return nil }

        label.append(.init(string: label.length == .zero ? address : ":\(address)"))
        label.addAttribute(.font, value: font, range: NSRange(location: .zero, length: label.length))
        return (label, url)
    }
}

// MARK: Detect link ADM address
// - ex: https://anydomainOrIP?address=U9821606738809290000&label=John+Doe
final class MarkdownLinkAdm: MarkdownAdmLink {
    static let expression = makeExpression(
        #"(?i)\b(?:https?://|www\d{0,3}[.]|[a-z0-9.\-]{1,253}[.][a-z]{2,4}/)"#
            + #"[^\s()<>]{0,2000}?\?address=U[0-9]{6,20}"#
            + #"(?:[^\s()<>]{0,2000}[^\s`!()\[\]{};:'".,<>?«»“”‘’])?"#
    )

    func makeLink(
        _ match: NSTextCheckingResult,
        text: NSAttributedString
    ) -> (text: NSMutableAttributedString, url: URL)? {
        guard
            let adm = text.attributedSubstring(from: match.range).string.getAdamantAddress(),
            var components = URLComponents(string: "adm:\(adm.address)")
        else { return nil }

        components.queryItems = [
            adm.name.map { URLQueryItem(name: "label", value: $0) },
            adm.message.map { URLQueryItem(name: "message", value: $0) }
        ].compactMap { $0 }

        let address = NSMutableAttributedString(
            string: adm.address,
            attributes: text.attributes(at: match.range.location, effectiveRange: nil)
        )

        return components.url.map { (address, $0) }
    }
}

private func makeExpression(_ pattern: String) -> NSRegularExpression {
    do {
        return try NSRegularExpression(pattern: pattern, options: .dotMatchesLineSeparators)
    } catch {
        preconditionFailure("Wrong regular expression: \(pattern)")
    }
}

// MARK: Markdown Code
final class MarkdownCodeAdamant: MarkdownCommonElement {
    private static let regex = "\\`[^\\`]*(?:\\`\\`[^\\`]*)*\\`"
    private let char = "`"

    var font: MarkdownFont?
    var color: MarkdownColor?
    var textHighlightColor: MarkdownColor?
    var textBackgroundColor: MarkdownColor?

    var regex: String {
        return MarkdownCodeAdamant.regex
    }

    init(
        font: MarkdownFont? = MarkdownCode.defaultFont,
        color: MarkdownColor? = nil,
        textHighlightColor: MarkdownColor? = MarkdownCode.defaultHighlightColor,
        textBackgroundColor: MarkdownColor? = MarkdownCode.defaultBackgroundColor
    ) {
        self.font = font
        self.color = color
        self.textHighlightColor = textHighlightColor
        self.textBackgroundColor = textBackgroundColor
    }

    func addAttributes(_ attributedString: NSMutableAttributedString, range: NSRange) {
        var matchString: String = attributedString.attributedSubstring(from: range).string
        matchString = matchString.replacingOccurrences(of: char, with: "")
        attributedString.replaceCharacters(in: range, with: matchString)

        var codeAttributes = attributes

        textHighlightColor.flatMap {
            codeAttributes[NSAttributedString.Key.foregroundColor] = $0
        }
        textBackgroundColor.flatMap {
            codeAttributes[NSAttributedString.Key.backgroundColor] = $0
        }
        font.flatMap { codeAttributes[NSAttributedString.Key.font] = $0 }

        attributedString.addAttributes(
            codeAttributes,
            range: NSRange(location: range.location, length: matchString.utf16.count)
        )
    }

    func match(_ match: NSTextCheckingResult, attributedString: NSMutableAttributedString) {
        addAttributes(attributedString, range: match.range)
    }
}

// MARK: Detect file emoji & count
// - ex: 📄2
final class MarkdownFileRaw: MarkdownElement {
    private let emoji: String
    private let matchFont: UIFont

    init(
        emoji: String,
        font: UIFont
    ) {
        self.emoji = emoji
        self.matchFont = font
    }

    var regex: String {
        return "\(emoji)\\d{0,2}"
    }

    func regularExpression() throws -> NSRegularExpression {
        try NSRegularExpression(pattern: regex, options: .dotMatchesLineSeparators)
    }

    func match(_ match: NSTextCheckingResult, attributedString: NSMutableAttributedString) {
        let attributesColor: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.lightGray,
            .font: matchFont,
            .baselineOffset: -3.0
        ]

        let nsString = (attributedString.string as NSString)
        let matchText = nsString.substring(with: match.range)

        let textWithoutEmoji = matchText.replacingOccurrences(of: emoji, with: "")
        let countRange = (matchText as NSString).range(of: textWithoutEmoji)
        let emojiRange = (matchText as NSString).range(of: emoji)

        let range = NSRange(
            location: match.range.location + emojiRange.length,
            length: countRange.length
        )

        attributedString.addAttributes(
            attributesColor,
            range: range
        )
    }
}

