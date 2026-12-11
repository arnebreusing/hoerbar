// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "HoerbarKit",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(
            name: "HoerbarKit",
            targets: ["HoerbarKit"]
        ),
        .executable(
            name: "api-probe",
            targets: ["APIProbe"]
        )
    ],
    targets: [
        .target(
            name: "HoerbarKit",
            path: "Sources/HoerbarKit"
        ),
        .executableTarget(
            name: "APIProbe",
            dependencies: ["HoerbarKit"],
            path: "Sources/APIProbe"
        ),
        .testTarget(
            name: "HoerbarKitTests",
            dependencies: ["HoerbarKit"],
            path: "Tests/HoerbarKitTests"
        )
    ]
)
