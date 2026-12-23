//
//  PinAttemptsLimiterTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import XCTest

@testable import Adamant

final class PinAttemptsLimiterTests: XCTestCase {
    private var store: SecureStoreFake!
    private var clock: Clock!
    private var sut: PinAttemptsLimiter!

    override func setUp() {
        super.setUp()
        store = .init()
        clock = .init()
        sut = makeLimiter()
    }

    func test_firstFailures_haveNoDelay() {
        fail(times: 4)
        XCTAssertEqual(sut.delay, 0)
    }

    func test_delay_grows() {
        fail(times: 5)
        XCTAssertEqual(sut.delay, 60)

        for delay in [300.0, 900, 3600, 3600] {
            clock.uptime += sut.delay
            XCTAssertEqual(sut.delay, 0)
            fail(times: 1)
            XCTAssertEqual(sut.delay, delay)
        }
    }

    func test_delay_decreasesWithTime() {
        fail(times: 5)
        clock.uptime += 20
        XCTAssertEqual(sut.delay, 40)
    }

    func test_delay_staysAfterRestartOfApp() {
        fail(times: 5)
        XCTAssertEqual(makeLimiter().delay, 60)
    }

    func test_delay_startsAgainAfterRestartOfDevice() {
        fail(times: 5)
        clock.uptime = 10
        XCTAssertEqual(sut.delay, 50)
    }

    func test_reset() {
        fail(times: 6)
        sut.reset()
        XCTAssertEqual(sut.delay, 0)
        fail(times: 4)
        XCTAssertEqual(sut.delay, 0)
    }
}

extension PinAttemptsLimiterTests {
    private func makeLimiter() -> PinAttemptsLimiter {
        .init(secureStore: store, uptime: { [clock = clock!] in clock.uptime })
    }

    private func fail(times: Int) {
        for _ in 0..<times { sut.saveFailure() }
    }
}

private final class Clock: @unchecked Sendable {
    var uptime: TimeInterval = 100_000
}

private final class SecureStoreFake: SecureStore, @unchecked Sendable {
    private var values: [String: Data] = [:]

    func get<T: Decodable>(_ key: String) -> T? {
        values[key].flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    func set<T: Encodable>(_ value: T, for key: String) {
        values[key] = try? JSONEncoder().encode(value)
    }

    func remove(_ key: String) {
        values[key] = nil
    }
}
