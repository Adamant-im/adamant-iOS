//
//  EthApiServiceProtocolMock.swift
//  Adamant
//
//  Created by Christian Benua on 15.01.2025.
//  Copyright © 2025 Adamant. All rights reserved.
//

import CommonKit
import Foundation
@preconcurrency import Web3Core
import web3swift

@testable import Adamant

final class EthApiServiceProtocolMock: EthApiServiceProtocol, @unchecked Sendable {

    var api: EthApiCore!
    var web3: Web3!

    func requestWeb3<Output>(
        waitsForConnectivity: Bool,
        _ request: @escaping @Sendable (Web3) async throws -> Output
    ) async -> WalletServiceResult<Output> {
        await api.performRequest(
            origin: .mock
        ) { _ in
            try await request(self.web3)
        }
    }

    func requestApiCore<Output>(
        waitsForConnectivity: Bool,
        _ request: @escaping @Sendable (APICoreProtocol, NodeOrigin) async -> ApiServiceResult<Output>
    ) async -> WalletServiceResult<Output> {
        await request(
            api.apiCore,
            .mock
        ).mapError { $0.asWalletServiceError() }
    }

    func setKeystoreManager(_ keystoreManager: KeystoreManager) async {
        await api.setKeystoreManager(keystoreManager)
    }

    func fetchBlockTimestamp(blockNumberHex: String) async throws -> Date {
        fatalError("\(#file).\(#function) is not implemented")
    }

    var nodesInfo: CommonKit.NodesListInfo {
        fatalError("\(#file).\(#function) is not implemented")
    }

    var nodesInfoPublisher: CommonKit.AnyObservable<CommonKit.NodesListInfo> {
        fatalError("\(#file).\(#function) is not implemented")
    }

    func healthCheck() {
        fatalError("\(#file).\(#function) is not implemented")
    }
}
