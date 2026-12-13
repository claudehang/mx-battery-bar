// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MXBatteryBar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MXBatteryBar", targets: ["MXBatteryBar"])
    ],
    targets: [
        .target(
            name: "MXBatteryCore",
            path: "Sources/MXBatteryCore"
        ),
        .executableTarget(
            name: "MXBatteryBar",
            dependencies: ["MXBatteryCore"],
            path: "Sources/MXBatteryBar"
        ),
        .testTarget(
            name: "MXBatteryBarTests",
            dependencies: ["MXBatteryCore"],
            path: "Tests/MXBatteryBarTests"
        )
    ]
)
