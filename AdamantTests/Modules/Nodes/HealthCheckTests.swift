//
//  HealthCheckTests.swift
//  AdamantTests
//
//  Copyright © 2026 Adamant. All rights reserved.
//

import Combine
import CommonKit
import XCTest

final class HealthCheckTests: XCTestCase {
    private var storage: NodesStorageStub!
    private var service: NodeServiceStub!

    override func setUp() {
        super.setUp()
        storage = .init(nodesCount: 2)
        service = .init()
    }

    override func tearDown() {
        storage = nil
        service = nil
        super.tearDown()
    }

    func test_request_usesNextNodeAfterNetworkError() async {
        let sut = await makeSUT()
        let counter = Counter()

        let result = await sut.request(waitsForConnectivity: false) { _, _ -> Result<Int, ApiServiceError> in
            counter.increase() == 1 ? .failure(.noNetworkError) : .success(1)
        }

        XCTAssertEqual(try? result.get(), 1)
        XCTAssertEqual(counter.value, 2)
    }

    func test_request_withoutWaiting_failsAfterAllNodes() async {
        let sut = await makeSUT()
        let counter = Counter()

        let result = await sut.request(waitsForConnectivity: false) { _, _ -> Result<Int, ApiServiceError> in
            counter.increase()
            return .failure(.noNetworkError)
        }

        XCTAssertThrowsError(try result.get())
        XCTAssertEqual(counter.value, 2)
    }

    func test_request_cancelledWhileWaiting_isFinished() async {
        storage.set(status: .offline)
        service.set(result: .failure(.noNetworkError))
        let sut = await makeSUT(waitsForNodes: false)

        let task = Task {
            await sut.request(waitsForConnectivity: true) { _, _ -> Result<Int, ApiServiceError> in .success(1) }
        }

        try? await Task.sleep(interval: 0.2)
        task.cancel()

        let isFinished = expectation(description: "The request is finished")
        Task {
            if case .success = await task.value { XCTFail("The request must be cancelled") }
            isFinished.fulfill()
        }

        await fulfillment(of: [isFinished], timeout: 3)
    }

    func test_request_whileWaiting_doesNotRepeatContinuously() async {
        let sut = await makeSUT()
        let counter = Counter()

        let task = Task {
            await sut.request(waitsForConnectivity: true) { _, _ -> Result<Int, ApiServiceError> in
                counter.increase()
                return .failure(.noNetworkError)
            }
        }

        try? await Task.sleep(interval: 0.5)
        XCTAssertEqual(counter.value, 2)
        task.cancel()
        _ = await task.value
    }

    func test_healthCheck_hugeHeight_isNotCrash() async {
        service.set(result: .success(.init(ping: 1, height: .max, wsEnabled: false, wsPort: nil, version: nil)))
        let sut = await makeSUT()

        await sut.healthCheckInternal()

        // The first check starts on its own, and a node is not asked again until it answers
        for _ in 0..<40 where storage.heights != [.max, .max] {
            try? await Task.sleep(interval: 0.05)
        }

        XCTAssertEqual(storage.heights, [.max, .max])
        XCTAssertEqual(storage.statuses, [.allowed, .allowed])
    }

    private func makeSUT(
        waitsForNodes: Bool = true
    ) async -> BlockchainHealthCheckWrapper<NodeServiceStub> {
        let sut = BlockchainHealthCheckWrapper(
            service: service,
            nodesStorage: storage,
            nodesAdditionalParamsStorage: NodesAdditionalParamsStorageStub(),
            isActive: true,
            params: .init(
                group: .adm,
                name: "Test",
                normalUpdateInterval: 100,
                crucialUpdateInterval: 100,
                minNodeVersion: nil,
                nodeHeightEpsilon: 5
            ),
            connection: Just(true).eraseToAnyPublisher()
        )

        if waitsForNodes {
            _ = await sut.nodesInfoPublisher.values.first { $0.chosenNodeId != nil }
        }

        return sut
    }
}

// MARK: - Stubs

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: Int = .zero

    var value: Int {
        lock.withLock { _value }
    }

    @discardableResult
    func increase() -> Int {
        lock.withLock {
            _value += 1
            return _value
        }
    }
}

private final class NodeServiceStub: BlockchainHealthCheckableService, @unchecked Sendable {
    private let lock = NSLock()

    private var result: Result<NodeStatusInfo, ApiServiceError> = .success(
        .init(ping: 1, height: 100, wsEnabled: false, wsPort: nil, version: nil)
    )

    func set(result: Result<NodeStatusInfo, ApiServiceError>) {
        lock.withLock { self.result = result }
    }

    func getStatusInfo(origin _: NodeOrigin) async -> Result<NodeStatusInfo, ApiServiceError> {
        lock.withLock { result }
    }
}

private final class NodesStorageStub: NodesStorageProtocol, @unchecked Sendable {
    private let subject: CurrentValueSubject<[Node], Never>
    private let lock = NSRecursiveLock()

    var statuses: [NodeConnectionStatus?] {
        subject.value.map(\.connectionStatus)
    }

    var heights: [Int?] {
        subject.value.map(\.height)
    }

    var nodesPublisher: AnyObservable<[NodeGroup: [Node]]> {
        subject.map { [.adm: $0] }.eraseToAnyPublisher()
    }

    init(nodesCount: Int) {
        subject = .init(
            (0..<nodesCount).map {
                var node = Node.makeDefaultNode(url: URL(string: "https://node\($0).test")!)
                // An available node always has a height, a check resets the status of a node without it
                node.connectionStatus = .allowed
                node.height = 100
                return node
            }
        )
    }

    func set(status: NodeConnectionStatus) {
        subject.value.map(\.id).forEach { id in
            updateNode(id: id, group: .adm) { $0.connectionStatus = status }
        }
    }

    func getNodesPublisher(group _: NodeGroup) -> AnyObservable<[Node]> {
        subject.eraseToAnyPublisher()
    }

    func updateNode(id: UUID, group _: NodeGroup, mutate: (inout Node) -> Void) {
        lock.withLock {
            var nodes = subject.value
            guard let index = nodes.firstIndex(where: { $0.id == id }) else { return }
            mutate(&nodes[index])
            subject.value = nodes
        }
    }

    func addNode(_: Node, group _: NodeGroup) {}
    func resetNodes(_: Set<NodeGroup>) {}
    func removeNode(id _: UUID, group _: NodeGroup) {}
}

private struct NodesAdditionalParamsStorageStub: NodesAdditionalParamsStorageProtocol {
    func isFastestNodeMode(group _: NodeGroup) -> Bool { true }
    func fastestNodeMode(group _: NodeGroup) -> AnyObservable<Bool> { Just(true).eraseToAnyPublisher() }
    func setFastestNodeMode(groups _: Set<NodeGroup>, value _: Bool) {}
    func setFastestNodeMode(group _: NodeGroup, value _: Bool) {}
}
