//
//  EthWalletServiceTests.swift
//  Adamant
//
//  Created by Christian Benua on 15.01.2025.
//  Copyright © 2025 Adamant. All rights reserved.
//

import BigInt
import CommonKit
import Web3Core
import XCTest

@testable import Adamant
@testable import web3swift

final class EthWalletServiceTests: XCTestCase {
    private var sut: EthWalletService!

    private var apiCoreMock: APICoreProtocolMock!
    private var ethApiMock: EthApiServiceProtocolMock!
    private var walletStorage: EthWalletStorage!
    private var web3ProviderMock: Web3ProviderMock!
    private var increaseFeeServiceMock: IncreaseFeeServiceMock!
    private var keystoreManager: KeystoreManager!
    private var ethMock: IEthMock!
    private var web3: Web3!
    private var session: URLSession!

    override func setUp() async throws {
        try await super.setUp()
        apiCoreMock = APICoreProtocolMock()
        ethApiMock = EthApiServiceProtocolMock()
        web3ProviderMock = Web3ProviderMock()
        web3 = Web3(provider: web3ProviderMock)
        ethMock = IEthMock()
        web3.ethInstance = ethMock
        ethMock._provider = web3ProviderMock
        ethApiMock.api = EthApiCore(apiCore: apiCoreMock)
        ethApiMock.web3 = web3
        session = makeSession()
        web3ProviderMock.session = session
        let store = try XCTUnwrap(try makeKeystore())

        walletStorage = .init(keystore: store, unicId: "ERC20ETH")
        keystoreManager = .init([store])
        increaseFeeServiceMock = IncreaseFeeServiceMock()

        sut = EthWalletService()
        sut.increaseFeeService = increaseFeeServiceMock
        sut.setWalletForTests(walletStorage.getWallet())
        sut.ethApiService = ethApiMock
        increaseFeeServiceMock.given(.isIncreaseFeeEnabled(for: .any, willReturn: false))
    }

    override func tearDown() {
        sut = nil
        apiCoreMock = nil
        ethApiMock = nil
        walletStorage = nil
        web3ProviderMock = nil
        increaseFeeServiceMock = nil
        web3 = nil
        keystoreManager = nil
        MockURLProtocol.requestHandler = nil
        super.tearDown()
    }

    func test_createTransaction_noWalletThrowsError() async throws {
        // GIVEN
        sut.setWalletForTests(nil)

        // WHEN
        let result = await Result(catchingAsync: {
            try await self.sut.createTransaction(
                recipient: "recipient",
                amount: 10,
                fee: 0.1,
                comment: nil
            )
        })

        // THEN
        XCTAssertEqual(result.error as? WalletServiceError, .notLogged)
    }

    func test_createTransaction_invalidAddressThrowsError() async throws {
        // WHEN
        let result = await Result(catchingAsync: {
            try await self.sut.createTransaction(
                recipient: Constants.invalidEthAddress,
                amount: 10,
                fee: 0.1,
                comment: nil
            )
        })

        // THEN
        XCTAssertEqual(result.error as? WalletServiceError, .accountNotFound)
    }

    func test_createTransaction_invalidAmountThrowsError() async throws {
        // WHEN
        let result = await Result(catchingAsync: {
            try await self.sut.createTransaction(
                recipient: Constants.toEthAddress,
                amount: Decimal.nan,
                fee: 0.1,
                comment: nil
            )
        })

        // THEN
        XCTAssertEqual(result.error as? WalletServiceError, .invalidAmount(.nan))
    }

    func test_createTransaction_noKeystoreManagerThrowsError() async throws {
        // WHEN
        let result = await Result(catchingAsync: {
            try await self.sut.createTransaction(
                recipient: Constants.toEthAddress,
                amount: 10,
                fee: 0.1,
                comment: nil
            )
        })

        // THEN
        switch result.error as? WalletServiceError {
        case .internalError?:
            break
        default:
            XCTFail("Expected `.internalError`, got :\(String(describing: result.error))")
        }
    }

    func test_createTransaction_correctFields() async throws {
        // GIVEN
        await setupKeyStoreManager()
        makeTransactionsCountMock()

        // WHEN
        let result = await Result(catchingAsync: {
            try await self.sut.createTransaction(
                recipient: Constants.toEthAddress,
                amount: 10,
                fee: 0.1,
                comment: nil
            )
        })

        // THEN
        XCTAssertNil(result.error)
        let transaction = try XCTUnwrap(result.value)
        XCTAssertEqual(transaction.from?.address, Constants.ethAddress)
        XCTAssertEqual(transaction.to.address, Constants.toEthAddress)
        XCTAssertEqual(transaction.nonce, BigUInt(exactly: Constants.nonce))
        XCTAssertEqual(transaction.gasPrice, BigUInt(clamping: 11).toWei())
        XCTAssertEqual(transaction.encode(), Constants.expectedTxData)
        XCTAssertEqual(transaction.hashForSignature(), Constants.expectedSignatureHash)
    }

    func test_createAndSendTransaction_sendsCorrectData() async throws {
        // GIVEN
        var didCallSendMock = false
        await setupKeyStoreManager()
        makeTransactionsCountMock()

        // WHEN
        let result = await Result(catchingAsync: {
            try await self.sut.createTransaction(
                recipient: Constants.toEthAddress,
                amount: 10,
                fee: 0.1,
                comment: nil
            )
        })

        let transaction = try XCTUnwrap(result.value)
        let data = try XCTUnwrap(transaction.encode())
        let hash = data.toHexString().addHexPrefix()
        makeEthSendMock(expectedHash: hash) { didCallSendMock = true }

        let sendResult = await Result {
            try await self.sut.sendTransaction(transaction)
        }

        // THEN
        XCTAssertNil(sendResult.error)
        XCTAssertTrue(ethMock.invokedSendRaw)
        XCTAssertTrue(didCallSendMock)
    }

    func test_createTransaction_estimatesGasForRealTransfer() async throws {
        // GIVEN
        await setupKeyStoreManager()
        makeTransactionsCountMock()
        ethMock.stubbedEstimateGas = 207_391

        // WHEN
        let transaction = try await sut.createTransaction(
            recipient: Constants.toEthAddress,
            amount: 10,
            fee: 0.1,
            comment: nil
        )

        // THEN
        let estimated = try XCTUnwrap(ethMock.invokedEstimateGasParameters)
        XCTAssertEqual(estimated.to.address, Constants.toEthAddress)
        XCTAssertEqual(estimated.from?.address, Constants.ethAddress)
        XCTAssertGreaterThan(estimated.value, 0)
        XCTAssertEqual(transaction.gasLimit, 217_760)
    }

    func test_createTransaction_muchBiggerFeeThrowsError() async throws {
        // GIVEN
        await setupKeyStoreManager()
        makeTransactionsCountMock()

        // WHEN
        let result = await Result(catchingAsync: {
            try await self.sut.createTransaction(
                recipient: Constants.toEthAddress,
                amount: 10,
                fee: 0.000000001,
                comment: nil
            )
        })

        // THEN
        XCTAssertEqual(result.error as? WalletServiceError, .feeIncreased)
    }

    func test_createTransaction_failedGasEstimateThrowsError() async throws {
        // GIVEN
        await setupKeyStoreManager()
        makeTransactionsCountMock()
        ethMock.stubbedEstimateGasError = URLError(.badServerResponse)

        // WHEN
        let result = await Result(catchingAsync: {
            try await self.sut.createTransaction(
                recipient: Constants.toEthAddress,
                amount: 10,
                fee: 0.1,
                comment: nil
            )
        })

        // THEN
        XCTAssertNotNil(result.error)
    }

    func test_updateFee_estimatesGasForRecipient() async throws {
        // GIVEN
        ethMock.stubbedEstimateGas = 100_000

        // WHEN
        await sut.updateFee(recipient: Constants.toEthAddress)

        // THEN
        XCTAssertEqual(ethMock.invokedEstimateGasParameters?.to.address, Constants.toEthAddress)
        // 11 Gwei * 105 000
        XCTAssertEqual(sut.transactionFee, Decimal(string: "0.001155"))
    }

    private func setupKeyStoreManager() async {
        await ethApiMock.setKeystoreManager(keystoreManager)
        web3ProviderMock.attachedKeystoreManager = keystoreManager
    }

    private func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    private func makeTransactionsCountMock() {
        let prevHandler = MockURLProtocol.requestHandler
        MockURLProtocol.requestHandler = MockURLProtocol.combineHandlers(
            prevHandler
        ) { request in
            guard let stream = request.httpBodyStream else { return nil }

            let ethBody = try JSONDecoder().decode(EthRequestBody.self, from: Data(reading: stream))
            guard ethBody.method == Constants.transactionCountResponseMethod else { return nil }

            return try self.makeResponseAndMockData(
                url: request.url!,
                ethResponse: EthAPIResponse(result: "\(Constants.nonce)")
            )
        }
    }

    private func makeEthSendMock(expectedHash: String, _ onCall: @escaping () -> Void) {
        let prevHandler = MockURLProtocol.requestHandler
        MockURLProtocol.requestHandler = MockURLProtocol.combineHandlers(
            prevHandler
        ) { request in
            guard let stream = request.httpBodyStream else { return nil }

            let ethBody = try JSONDecoder().decode(EthRequestBody.self, from: Data(reading: stream))
            guard ethBody.method == Constants.sendTransactionResponseMethod else { return nil }

            XCTAssertEqual(ethBody.params[0] as? String, expectedHash)
            onCall()
            return try self.makeResponseAndMockData(
                url: request.url!,
                ethResponse: EthAPIResponse(result: expectedHash)
            )
        }
    }

    private func makeResponseAndMockData<T: Codable>(
        url: URL,
        ethResponse: EthAPIResponse<T>
    ) throws -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!

        let mockData = try JSONEncoder().encode(ethResponse)
        return (response, mockData)
    }

    private func makeKeystore() throws -> BIP32Keystore? {
        try BIP32Keystore(
            mnemonics: "village lunch say patrol glow first hurt shiver name method dolphin sample",
            password: EthWalletService.walletPassword,
            mnemonicsPassword: "",
            language: .english,
            prefixPath: EthWalletService.walletPath
        )
    }
}

private enum Constants {
    static let transactionCountResponseMethod = "eth_getTransactionCount"
    static let sendTransactionResponseMethod = "eth_sendRawTransaction"

    static let expectedSignatureHash = Data([
        44, 187, 100, 135, 216, 75, 167, 65, 165, 213, 77, 209, 220, 177, 73, 216,
        241, 142, 168, 148, 69, 19, 211, 193, 44, 230, 171, 145, 55, 252, 179, 35
    ])
    static let expectedTxData = Data([
        248, 108, 2, 133, 2, 143, 166, 174, 0, 130, 90, 60, 148, 171, 253, 245,
        5, 255, 213, 88, 125, 158, 119, 7, 223, 180, 127, 69, 175, 31, 3, 226,
        117, 136, 138, 199, 35, 4, 137, 232, 0, 0, 128, 36, 160, 111, 244, 214,
        223, 109, 167, 92, 55, 166, 174, 233, 154, 250, 98, 53, 4, 167, 147, 141,
        121, 2, 5, 27, 31, 129, 49, 234, 247, 56, 100, 219, 21, 160, 109, 24,
        36, 235, 220, 71, 169, 240, 75, 188, 194, 34, 183, 28, 181, 118, 147, 86,
        176, 246, 18, 103, 236, 66, 62, 54, 196, 6, 3, 37, 107, 62
    ])

    static let nonce = 2

    static let ethAddress = "0xBA5CE20aE344CDBd6eAA01ffdDF1976d35Be142d"
    static let toEthAddress = "0xabfDF505fFd5587D9E7707dFB47F45AF1f03E275"
    static let invalidEthAddress = "0xBA5CE20aE344CDBd6eAA01ffdDF1976d35Be14"
}
