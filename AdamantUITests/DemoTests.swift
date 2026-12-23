//
//  DemoTests.swift
//  AdamantUITests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import XCTest

/// Opens the main screens of a debug build that works with `scripts/demo_server.py`.
///
/// Environment variables:
/// - `DEMO_LOCALES`: comma-separated keys of `scripts/demo_chats.json`, "en-US" by default
/// - `SCREENSHOTS_FOLDER`: where to save the screens for `scripts/app_store_screenshots.py`
@MainActor
final class DemoTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var app: XCUIApplication!

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
    }

    func test_mainScreens() throws {
        let locales = (environment["DEMO_LOCALES"] ?? "en-US").split(separator: ",").map(String.init)

        for locale in locales {
            try XCTContext.runActivity(named: locale) { _ in
                logIn(locale: locale)

                let chats = app.tables.cells
                XCTAssertTrue(wait(timeout: 60) { chats.count >= 5 }, "No chats")
                try save("chats", locale: locale, delay: 3)

                chats.element(boundBy: 0).tap()
                try save("transfers", locale: locale, delay: 8)
                goBack()

                chats.element(boundBy: 1).tap()
                try save("files", locale: locale, delay: 8)
                goBack()

                button("account-tab").tap()
                try save("account", locale: locale, delay: 10)

                openRow("visibleWallets")
                try save("wallets", locale: locale, delay: 3)
                goBack()

                // The first check runs together with the start of the app and shows a slow ping
                openRow("nds")
                wait(timeout: 6)
                goBack()
                openRow("nds")
                try save("nodes", locale: locale, delay: 6)
            }
        }
    }

    func test_sendMessage() {
        logIn(locale: "en-US")

        let chats = app.tables.cells
        XCTAssertTrue(wait(timeout: 60) { chats.count >= 5 }, "No chats")
        chats.element(boundBy: 2).tap()

        let input = app.textViews.firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 20), "No text field")
        input.tap()
        input.typeText("Message from a test")
        button("sendButton").tap()

        let message = NSPredicate(format: "label CONTAINS %@", "Message from a test")
        XCTAssertTrue(
            app.descendants(matching: .any).matching(message).firstMatch.waitForExistence(timeout: 20),
            "The message is not shown"
        )
    }

    /// Anyone can send any data to any account. One message must not make the app unusable.
    func test_hostileMessages() {
        logIn(locale: "hostile")

        let chats = app.tables.cells
        XCTAssertTrue(wait(timeout: 60) { chats.count >= 6 }, "No chats")

        for index in 0..<6 {
            chats.element(boundBy: index).tap()
            XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 20), "Chat \(index) is not opened")
            wait(timeout: 3)
            // Older messages
            app.swipeDown()
            app.swipeDown()
            wait(timeout: 1)
            XCTAssertEqual(app.state, .runningForeground, "The app has crashed in chat \(index)")
            goBack()
        }

        XCTAssertTrue(wait(timeout: 20) { chats.count >= 6 }, "The app doesn't show the chats anymore")
    }
}

extension DemoTests {
    fileprivate func logIn(locale: String) {
        let server = environment["DEMO_SERVER"] ?? "http://127.0.0.1:8080"
        let systemLocale = systemLocales[locale] ?? "en_US"
        let language = locale.hasPrefix("zh") ? "zh-Hans" : String(systemLocale.prefix(2))

        app = XCUIApplication()
        app.launchArguments = [
            "-demoServer", "\(server)/\(locale)",
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", systemLocale,
            "-app.welcomeScreensIsShown", "YES"
        ]
        app.launch()

        let passphrase = app.secureTextFields.firstMatch
        XCTAssertTrue(passphrase.waitForExistence(timeout: 60), "No login screen")
        passphrase.tap()
        // The account exists only on the demo server
        passphrase.typeText("crystal garden museum lawn velvet solar pencil harvest orbit tunnel canvas game")

        // Nodes may answer too late while the simulator is starting. Such a login fails and starts a new check of nodes
        let login = app.cells["login"]
        for _ in 0..<4 where passphrase.exists && login.isHittable {
            login.tap()
            wait(timeout: 25) { !passphrase.exists }
        }

        XCTAssertFalse(passphrase.exists, "The login screen is still open")
        XCTAssertTrue(button("chats_tab").waitForExistence(timeout: 60), "Not logged in")
    }

    fileprivate func button(_ identifier: String) -> XCUIElement {
        app.buttons.matching(identifier: identifier).firstMatch
    }

    fileprivate func openRow(_ identifier: String) {
        let row = app.cells[identifier]
        for _ in 0..<5 where !row.exists || !row.isHittable {
            app.tables.firstMatch.swipeUp(velocity: .slow)
        }
        row.tap()
    }

    /// iPad shows the list and the details at once
    fileprivate func goBack() {
        guard !isPad else { return }
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    @discardableResult
    fileprivate func wait(timeout: TimeInterval, until condition: () -> Bool = { false }) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else { return false }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return true
    }

    fileprivate func save(_ name: String, locale: String, delay: TimeInterval) throws {
        // Balances, statuses and pictures appear without any visible event to wait for
        wait(timeout: delay)

        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(locale)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let path = environment["SCREENSHOTS_FOLDER"] else { return }
        let folder = URL(fileURLWithPath: path)
            .appendingPathComponent(isPad ? "ipad" : "iphone")
            .appendingPathComponent(locale)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }
}

private let systemLocales = [
    "en-US": "en_US",
    "ru": "ru_RU",
    "de-DE": "de_DE",
    "es-ES": "es_ES",
    "fr-FR": "fr_FR",
    "ja": "ja_JP",
    "zh-Hans": "zh_CN",
    "ar-SA": "ar_SA"
]
