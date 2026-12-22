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
        .package(url: "https://github.com/krzyzanowskim/OpenSSL.git", .upToNextMinor(from: "1.1.180")),
        .package(url: "https://github.com/web3swift-team/web3swift", .upToNextMajor(from: "3.0.0"))
    ],
    targets: [
        .target(
            name: "BitcoinKit",
            dependencies: ["BitcoinKitPrivate", .product(name: "web3swift", package: "web3swift")]
        ),
        .target(
            name: "BitcoinKitPrivate",
            dependencies: [.product(name: "OpenSSL", package: "OpenSSL"), .product(name: "web3swift", package: "web3swift")]
        )
    ]
)
