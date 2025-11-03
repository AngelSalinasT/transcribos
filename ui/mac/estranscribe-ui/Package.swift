// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "estranscribe-ui",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "estranscribe-ui",
            path: "Sources"
        )
    ]
)
