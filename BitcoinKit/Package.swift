// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BitcoinKit",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(name: "BitcoinKit", targets: ["BitcoinKit"])
    ],
    dependencies: [
        // The same version as in web3swift
        .package(url: "https://github.com/GigaBitcoin/secp256k1.swift", .upToNextMinor(from: "0.17.0"))
    ],
    targets: [
        .target(
            name: "BitcoinKit",
            dependencies: [
                .product(name: "secp256k1", package: "secp256k1.swift")
            ]
        )
    ]
)
