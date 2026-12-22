//
//  AnyChatUpdatingNotificator.swift
//  Adamant
//
//  Created by Sergei Veretennikov on 15.04.2025.
//  Copyright © 2025 Adamant. All rights reserved.
//

import CommonKit
import Foundation

protocol AnyChatUpdatingNotificator {
    var needToShowChatUpdateSpinnerObserver: AnyObservable<Bool> { get }

    func updateLastUpdateTime()
    func startMonitoring()
    func stopMonitoring()
}

final class ChatUpdatingNotificator: AnyChatUpdatingNotificator {
    @ObservableValue private var needToShowChatUpdateSpinner: Bool = false
    private var lastUpdate: Date?
    private var continuation: AsyncStream<Void>.Continuation?
    private var dateOfLongAwait: Date? {
        lastUpdate?.addingTimeInterval(AppDelegate.Constants.updateChatsInterval + 3)
    }

    var needToShowChatUpdateSpinnerObserver: AnyObservable<Bool> { $needToShowChatUpdateSpinner.eraseToAnyPublisher() }

    init() {}

    func updateLastUpdateTime() {
        self.lastUpdate = .init()
        needToShowChatUpdateSpinner = false
    }

    func startMonitoring() {
        guard continuation == nil else { return }
        let stream = AsyncStream<Void> { continuation in
            self.continuation = continuation
        }

        Task {
            for await _ in stream {
                if let dateOfLongAwait, dateOfLongAwait <= .now {
                    needToShowChatUpdateSpinner = dateOfLongAwait <= .now
                } else {
                    needToShowChatUpdateSpinner = false
                }

                try? await Task.sleep(interval: 0.5)
                guard !Task.isCancelled else { return }
                self.continuation?.yield()
            }
        }
        self.continuation?.yield()
    }

    func stopMonitoring() {
        continuation?.finish()
        continuation = nil
        lastUpdate = nil
        needToShowChatUpdateSpinner = false
    }
}
