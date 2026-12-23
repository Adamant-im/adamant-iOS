// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "CommonKit",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        // Products define the executables and libraries a package produces,
        // making them visible to other packages.
        .library(
            name: "CommonKit",
            targets: ["CommonKit"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/krzyzanowskim/CryptoSwift.git", .upToNextMinor(from: "1.10.0")),
        // The same version as in web3swift
        .package(url: "https://github.com/attaswift/BigInt.git", .upToNextMinor(from: "5.4.0")),
        .package(url: "https://github.com/SnapKit/SnapKit.git", .upToNextMajor(from: "6.0.0")),
        .package(url: "https://github.com/jedisct1/swift-sodium.git", .upToNextMinor(from: "0.12.0")),
        .package(url: "https://github.com/bmoliveira/MarkdownKit.git", .upToNextMinor(from: "1.7.3")),
        .package(url: "https://github.com/kishikawakatsumi/KeychainAccess.git", .upToNextMinor(from: "4.2.2")),
        .package(url: "https://github.com/RNCryptor/RNCryptor.git", .upToNextMinor(from: "5.2.0")),
        .package(url: "https://github.com/Alamofire/Alamofire.git", .upToNextMinor(from: "5.12.2")),
        .package(url: "https://github.com/apple/swift-async-algorithms", .upToNextMinor(from: "1.1.7")),
        .package(path: "../BitcoinKit"),
        .package(path: "../AdamantWalletsKit")
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "CommonKit",
            dependencies: [
                .product(name: "Clibsodium", package: "swift-sodium"),
                .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
                "CryptoSwift",
                "BigInt",
                "SnapKit",
                "MarkdownKit",
                "KeychainAccess",
                "RNCryptor",
                "Alamofire",
                "BitcoinKit",
                .product(name: "AdamantWalletsKit", package: "AdamantWalletsKit")
            ],
            resources: [
                .process("./Assets/GitData.plist")
            ]
        ),
        .testTarget(
            name: "CommonKitTests",
            dependencies: ["CommonKit"]
        )
    ]
)
