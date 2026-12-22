//
//  IPFS+Constants.swift
//  Adamant
//
//  Created by Stanislav Jelezoglo on 10.04.2024.
//  Copyright © 2024 Adamant. All rights reserved.
//

import AdamantWalletsKit
import CommonKit
import Foundation

extension IPFSApiService {
    static var symbol: String {
        "IPFS"
    }

    static private var ipfsService: CoinInfoDTO.Service? {
        CoinInfoProvider.storage?["ADM"]?
            .services?
            .ipfsNode
    }

    static private var nodeThreshold: Int {
        return if let admIpfsThreshold = ipfsService?.healthCheck?.threshold {
            admIpfsThreshold / 1_000_000
        } else {
            6
        }
    }

    static private var normalUpdateInterval: TimeInterval {
        return if let admIpfsNormalUpdateInterval = ipfsService?.healthCheck?.normalUpdateInterval {
            TimeInterval(admIpfsNormalUpdateInterval / 1_000)
        } else {
            300
        }
    }

    static private var crucialUpdateInterval: TimeInterval {
        return if let admIpfsCrucialUpdateInterval = ipfsService?.healthCheck?.crucialUpdateInterval {
            TimeInterval(admIpfsCrucialUpdateInterval / 1_000)
        } else {
            30
        }
    }

    static var nodes: [Node] {
        ipfsService?.list.compactMap { node in
            URL(string: node.url).map {
                Node.makeDefaultNode(url: $0, altUrl: node.altIp.flatMap { URL(string: $0) })
            }
        } ?? []
    }

    static let healthCheckParameters = BlockchainHealthCheckParams(
        group: .ipfs,
        name: symbol,
        normalUpdateInterval: normalUpdateInterval,
        crucialUpdateInterval: crucialUpdateInterval,
        minNodeVersion: nil,
        nodeHeightEpsilon: nodeThreshold
    )
}
