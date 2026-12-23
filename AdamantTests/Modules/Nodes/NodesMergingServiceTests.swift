//
//  NodesMergingServiceTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

final class NodesMergingServiceTests: XCTestCase {
    private let sut = NodesMergingService()

    func test_merge_removesOutdatedDefaultNodes() {
        let result = sut.merge(
            savedNodes: [.adm: [makeNode("https://old.adamant.im"), makeNode("https://kept.adamant.im")]],
            defaultNodes: [.adm: [makeNode("https://kept.adamant.im"), makeNode("https://new.adamant.im")]]
        )

        XCTAssertEqual(result[.adm]?.map { $0.mainOrigin.host }, ["kept.adamant.im", "new.adamant.im"])
    }

    func test_merge_keepsNodesAddedByUser() {
        var customNode = makeNode("https://my.node")
        customNode.type = .custom

        let result = sut.merge(
            savedNodes: [.adm: [customNode]],
            defaultNodes: [.adm: [makeNode("https://new.adamant.im")]]
        )

        XCTAssertEqual(result[.adm]?.map { $0.mainOrigin.host }, ["my.node", "new.adamant.im"])
    }

    func test_merge_keepsNodesDisabledByUser_andUpdatesAddresses() {
        var savedNode = makeNode("https://kept.adamant.im", altUrl: "http://1.1.1.1:36666")
        savedNode.isEnabled = false

        let result = sut.merge(
            savedNodes: [.adm: [savedNode]],
            defaultNodes: [.adm: [makeNode("https://kept.adamant.im", altUrl: "http://2.2.2.2:36666")]]
        )

        XCTAssertEqual(result[.adm]?.count, 1)
        XCTAssertEqual(result[.adm]?.first?.isEnabled, false)
        XCTAssertEqual(result[.adm]?.first?.altOrigin?.host, "2.2.2.2")
    }
}

extension NodesMergingServiceTests {
    fileprivate func makeNode(_ url: String, altUrl: String? = nil) -> Node {
        .makeDefaultNode(url: URL(string: url)!, altUrl: altUrl.flatMap { URL(string: $0) })
    }
}
