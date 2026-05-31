// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "safari-cli",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "SafariCore", targets: ["SafariCore"]),
        .library(name: "SafariCLI", targets: ["SafariCLI"]),
        .executable(name: "safari-cli", targets: ["safari_cli"]),
    ],
    targets: [
        .target(name: "SafariCore"),
        .target(
            name: "SafariCLI",
            dependencies: ["SafariCore"]
        ),
        .executableTarget(
            name: "safari_cli",
            dependencies: ["SafariCLI"],
            exclude: ["Resources/Info.plist"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker",
                    "-sectcreate",
                    "-Xlinker",
                    "__TEXT",
                    "-Xlinker",
                    "__info_plist",
                    "-Xlinker",
                    "Sources/safari_cli/Resources/Info.plist",
                ])
            ]
        ),
        .testTarget(
            name: "SafariCoreTests",
            dependencies: ["SafariCore"]
        ),
        .testTarget(
            name: "SafariCLITests",
            dependencies: ["SafariCLI", "SafariCore"]
        ),
    ]
)
