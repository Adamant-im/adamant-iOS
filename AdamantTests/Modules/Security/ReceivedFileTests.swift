//
//  ReceivedFileTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import FilesStorageKit
import XCTest

/// Files are described by other people, so the description can contain anything
final class ReceivedFileTests: XCTestCase {
    func test_safeFileName_staysInFolder() {
        let folder = URL(fileURLWithPath: "/folder/previews")
        let names = [
            "../../Library/Preferences/settings", "..", ".", "", " ", "/", "/etc/hosts", "a/b", "a\\b", "a:b", ".hidden",
            "\u{202E}gnp.exe", "line\nbreak", "\u{0}", String(repeating: "я", count: 5000)
        ]

        for name in names {
            let safeName = name.safeFileName
            let url = folder.appendingPathComponent(safeName).standardizedFileURL
            XCTAssertEqual(url.deletingLastPathComponent().path, folder.path, name)
            XCTAssertFalse(safeName.hasPrefix("."), name)
            XCTAssertFalse(safeName.isEmpty, name)
            XCTAssertLessThanOrEqual(safeName.utf8.count, 120, name)
        }
    }

    func test_safeFileName_keepsNormalNames() {
        for name in ["IMG_2041", "Отчёт за май (2)", "写真", "archive.tar", "👨‍👩‍👧 family", "v1.2-final"] {
            XCTAssertEqual(name.safeFileName, name)
        }
    }

    func test_fileID() {
        XCTAssertTrue("bafkreigh2akiscaildcqabsyg3dfr6chu3fgpregiymsck7e7aqa4s52zy".isValidFileID)
        XCTAssertTrue("QmYwAPJzv5CZsnA625s3Xf2nemtYgPpHdWEz79ojWnPbdG".isValidFileID)

        for id in ["", "../../x", "a/b", "a.b", "a?b=c", "a#b", "a%2Fb", "идентификатор", String(repeating: "a", count: 500)] {
            XCTAssertFalse(id.isValidFileID, id)
        }
    }

    func test_storage_rejectsWrongID() {
        let storage = FilesStorageKit()

        for id in ["../../x", "a/b", ""] {
            XCTAssertThrowsError(
                try storage.cacheFile(
                    id: id,
                    fileExtension: "txt",
                    url: nil,
                    decodedData: Data(),
                    encodedData: Data(),
                    ownerId: "U1",
                    recipientId: "U2",
                    saveEncrypted: true,
                    fileType: .other,
                    isPreview: false
                ),
                id
            )
        }
    }

    func test_storage_keepsFileInItsFolder() throws {
        let storage = FilesStorageKit()
        let id = "receivedFileTests"

        try storage.cacheFile(
            id: id,
            fileExtension: "/../../../x.txt",
            url: nil,
            decodedData: Data("text".utf8),
            encodedData: Data("text".utf8),
            ownerId: "U1",
            recipientId: "U2",
            saveEncrypted: false,
            fileType: .other,
            isPreview: false
        )

        let url = try storage.getFileURL(with: id).get()
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertEqual(url.standardizedFileURL.deletingLastPathComponent().lastPathComponent, "U2")
        XCTAssertEqual(try Data(contentsOf: url), Data("text".utf8))
    }

    func test_description_withWrongNumbers() throws {
        let sizes: [(String, Int64)] = [("9223372036854775807", 1 << 40), ("-5", 0), ("\"big\"", 0), ("1024", 1024)]
        for (json, expected) in sizes {
            XCTAssertEqual(try makeFile(#"{"size": \#(json)}"#).size, expected, json)
        }

        for json in ["[0, 0]", "[1e308, 1e-308]", "[-1, 5]", "[]", "[5, 0]", "\"wide\"", "null"] {
            XCTAssertNil(try makeFile(#"{"resolution": \#(json)}"#).resolution, json)
        }
        XCTAssertEqual(try makeFile(#"{"resolution": [1200, 900]}"#).resolution, CGSize(width: 1200, height: 900))

        for json in ["1e300", "-1", "\"long\"", "null"] {
            XCTAssertNil(try makeFile(#"{"duration": \#(json)}"#).duration, json)
        }
        XCTAssertEqual(try makeFile(#"{"duration": 12.5}"#).duration, 12.5)
    }
}

extension ReceivedFileTests {
    private func makeFile(_ json: String) throws -> RichMessageFile.File {
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8))
        return .init(try XCTUnwrap(object as? [String: Any]))
    }
}
