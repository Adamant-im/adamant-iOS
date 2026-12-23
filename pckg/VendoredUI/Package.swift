// swift-tools-version: 5.9

import PackageDescription

// Small UI libraries that are no longer maintained and were available only in CocoaPods
let package = Package(
    name: "VendoredUI",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(name: "MyLittlePinpad", targets: ["MyLittlePinpad"]),
        .library(name: "FreakingSimpleRoundImageView", targets: ["FreakingSimpleRoundImageView"])
    ],
    targets: [
        .target(
            name: "MyLittlePinpad",
            exclude: ["LICENSE"],
            resources: [.process("Resources")]
        ),
        .target(
            name: "FreakingSimpleRoundImageView",
            exclude: ["LICENSE"]
        )
    ]
)
