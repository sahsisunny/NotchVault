// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NotchVault",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "NotchVault", targets: ["NotchVault"]),
        .library(name: "NotchVaultCore", targets: ["NotchVaultCore"])
    ],
    targets: [
        .target(
            name: "NotchVaultCore",
            path: "Sources/NotchVaultCore"
        ),
        .executableTarget(
            name: "NotchVault",
            dependencies: ["NotchVaultCore"],
            path: "Sources/NotchVault",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "NotchVaultCoreTests",
            dependencies: ["NotchVaultCore"],
            path: "Tests/NotchVaultCoreTests"
        )
    ]
)
