// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ADBToolApp",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "ADBToolApp", targets: ["ADBToolApp"])
    ],
    targets: [
        .executableTarget(
            name: "ADBToolApp",
            path: "Sources/ADBToolApp"
        ),
        .testTarget(
            name: "ADBToolAppTests",
            dependencies: ["ADBToolApp"],
            path: "Tests/ADBToolAppTests"
        )
    ]
)
