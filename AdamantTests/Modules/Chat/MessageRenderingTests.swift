//
//  MessageRenderingTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import MarkdownKit
import XCTest

@testable import Adamant

final class MessageRenderingTests: XCTestCase {
    private var parser: MarkdownParser { ChatMessageFactory.markdownParser }

    // MARK: ADM links

    func test_simpleAddress_isLink() {
        let result = parser.parseMessage("Write to U3716604363012166999, please")

        XCTAssertEqual(result.string, "Write to U3716604363012166999, please")
        XCTAssertEqual(link(in: result, at: "U3716604363012166999"), "adm:U3716604363012166999")
    }

    func test_advancedAddress_showsLabelAndAddress() {
        let result = parser.parseMessage(
            "😀 [Джону Doe](adm:U9821606738809290000?label=John+Doe&message=Just+say+hello) 👍"
        )

        XCTAssertEqual(result.string, "😀 Джону Doe:U9821606738809290000 👍")
        XCTAssertEqual(
            link(in: result, at: "Джону Doe:U9821606738809290000"),
            "adm:U9821606738809290000?label=John+Doe&message=Just+say+hello"
        )
        XCTAssertNil(link(in: result, at: "👍"))
    }

    func test_advancedAddress_withoutLabel_showsAddress() {
        let result = parser.parseMessage("[](adm:U9821606738809290000)")

        XCTAssertEqual(result.string, "U9821606738809290000")
        XCTAssertEqual(link(in: result, at: "U9821606738809290000"), "adm:U9821606738809290000")
    }

    func test_twoAdvancedAddresses_areSeparateLinks() {
        let result = parser.parseMessage("[A](adm:U9821606738809290000)[B](adm:U3716604363012166999)")

        XCTAssertEqual(result.string, "A:U9821606738809290000B:U3716604363012166999")
        XCTAssertEqual(link(in: result, at: "A:U"), "adm:U9821606738809290000")
        XCTAssertEqual(link(in: result, at: "B:U"), "adm:U3716604363012166999")
    }

    func test_webAddress_isReplacedWithAdmAddress() {
        let result = parser.parseMessage(
            "See https://msg.adamant.im?address=U9821606738809290000&label=John+Doe."
        )

        XCTAssertEqual(result.string, "See U9821606738809290000.")
        XCTAssertEqual(
            link(in: result, at: "U9821606738809290000"),
            "adm:U9821606738809290000?label=John%20Doe"
        )
    }

    // MARK: Hostile texts

    func test_hostileTexts_areParsedQuickly() {
        let texts = [
            // The old expression doubled the search time with every fragment
            "https://a" + String(repeating: "?address=U1234567x", count: 200) + "((",
            String(repeating: "https://a.b?address=U1234567 ", count: 700),
            String(repeating: "[", count: 20_000),
            String(repeating: "[a](adm:", count: 2_500),
            String(repeating: "`", count: 19_999),
            String(repeating: "`a``", count: 5_000),
            String(repeating: "a.", count: 10_000),
            String(repeating: "**a _b ", count: 2_800),
            String(repeating: "\\a", count: 10_000),
            String(repeating: "<(`https://", count: 1_800),
            String(repeating: "#", count: 20_000)
        ]

        for text in texts {
            for text in [text, String(text.prefix(MessageDisplayLimits.formattedLength))] {
                let start = Date()
                _ = parser.parseMessage(text)
                _ = ChatMessageFactory.markdownReplyParser.parsePreview(text)
                XCTAssertLessThan(Date().timeIntervalSince(start), 2, String(text.prefix(20)))
            }
        }
    }

    func test_longText_isShownWithoutFormatting() {
        let text = "**bold** " + String(repeating: "a", count: MessageDisplayLimits.formattedLength)
        XCTAssertEqual(parser.parseMessage(text).string, text)
    }

    func test_preview_isLimited() {
        let text = String(repeating: "a", count: 1_000)
        XCTAssertEqual(parser.parsePreview(text).length, MessageDisplayLimits.previewLength + 1)
    }

    // MARK: Limits

    func test_limited_countsLinesAndScalars() {
        XCTAssertEqual("abc".limited(length: 3), "abc")
        XCTAssertEqual("abcd".limited(length: 3), "abc…")
        XCTAssertEqual("a\nb\nc".limited(length: 10, lines: 2), "a\nb…")
        XCTAssertEqual("".limited(length: 0), "")

        let combining = "e" + String(repeating: "\u{301}", count: 1_000)
        XCTAssertEqual(combining.limited(length: 10).unicodeScalars.count, 11)
    }

    private func link(in text: NSAttributedString, at substring: String) -> String? {
        let range = (text.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }

        var linkRange = NSRange()
        let url =
            text.attribute(
                .link,
                at: range.location,
                longestEffectiveRange: &linkRange,
                in: NSRange(location: .zero, length: text.length)
            ) as? URL

        return url?.absoluteString
    }
}
