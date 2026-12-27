// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CheckTokenCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CheckTokenCore", targets: ["CheckTokenCore"])
    ],
    targets: [
        .target(name: "CheckTokenCore", path: "Sources/CheckTokenCore"),
        .testTarget(name: "CheckTokenCoreTests", dependencies: ["CheckTokenCore"], path: "Tests/CheckTokenCoreTests")
    ]
)

