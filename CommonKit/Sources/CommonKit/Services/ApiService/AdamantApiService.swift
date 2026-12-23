//
//  AdamantApiService.swift
//  Adamant
//
//  Created by Anokhov Pavel on 06.01.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import Foundation

public typealias AdamantHealthCheck = BlockchainHealthCheckWrapper<AdamantApiCore>

private actor TasksStorage {
    private var cancelActions: [UUID: @Sendable () -> Void] = .init()

    func add(id: UUID, cancelAction: @escaping @Sendable () -> Void) {
        cancelActions[id] = cancelAction
    }

    func remove(id: UUID) {
        cancelActions[id] = nil
    }

    func cancelAll() {
        cancelActions.values.forEach { $0() }
        cancelActions.removeAll()
    }
}

public final class AdamantApiService: @unchecked Sendable {
    private let tasksStorage = TasksStorage()
    public let adamantCore: AdamantCore
    public let service: AdamantHealthCheck

    public init(
        healthCheckWrapper: AdamantHealthCheck,
        adamantCore: AdamantCore
    ) {
        service = healthCheckWrapper
        self.adamantCore = adamantCore
    }

    public func request<Output>(
        waitsForConnectivity: Bool = false,
        _ request: @Sendable @escaping (APICoreProtocol, NodeOrigin) async -> ApiServiceResult<Output>
    ) async -> ApiServiceResult<Output> {
        let task = Task { [service] in
            let result = await service.request(
                waitsForConnectivity: waitsForConnectivity
            ) { admApiCore, origin in
                await request(admApiCore.apiCore, origin)
            }

            guard case .failure = result, Task.isCancelled else { return result }
            return .failure(.requestCancelled)
        }

        let id = UUID()
        await tasksStorage.add(id: id) { task.cancel() }
        let result = await task.value
        await tasksStorage.remove(id: id)
        return result
    }

    public func cancelCurrentTasks() async {
        await tasksStorage.cancelAll()
    }
}

extension AdamantApiService: AdamantApiServiceProtocol {
    @MainActor
    public var nodesInfoPublisher: AnyObservable<NodesListInfo> { service.nodesInfoPublisher }

    @MainActor
    public var nodesInfo: NodesListInfo { service.nodesInfo }

    public func healthCheck() { service.healthCheck() }
}
