//
//  PinAttemptsLimiter.swift
//  Adamant
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import CommonKit
import Foundation

/// A PIN is short, so without pauses it can be found by trying all of them.
/// Uses the time since the start of the device, because the date can be changed in settings.
struct PinAttemptsLimiter {
    struct Failures: Codable, Equatable {
        var count: Int
        var uptime: TimeInterval
    }

    private let secureStore: SecureStore
    private let uptime: @Sendable () -> TimeInterval

    init(
        secureStore: SecureStore,
        uptime: @escaping @Sendable () -> TimeInterval = { Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9 }
    ) {
        self.secureStore = secureStore
        self.uptime = uptime
    }

    /// Seconds until the next attempt. Zero, if an attempt is allowed now.
    var delay: TimeInterval {
        guard let failures else { return .zero }

        let delay = Self.delay(failures: failures.count)
        let passed = uptime() - failures.uptime
        // After a restart of the device the pause starts again
        return max(delay - (passed >= .zero ? passed : uptime()), .zero)
    }

    func saveFailure() {
        secureStore.set(
            Failures(count: (failures?.count ?? .zero) + 1, uptime: uptime()),
            for: StoreKey.accountService.pinFailures
        )
    }

    func reset() {
        secureStore.remove(StoreKey.accountService.pinFailures)
    }

    static func delay(failures: Int) -> TimeInterval {
        switch failures {
        case ..<5: .zero
        case 5: 60
        case 6: 5 * 60
        case 7: 15 * 60
        default: 60 * 60
        }
    }
}

extension PinAttemptsLimiter {
    private var failures: Failures? {
        secureStore.get(StoreKey.accountService.pinFailures)
    }
}
