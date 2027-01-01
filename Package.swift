// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Nekote",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "NekoteCore"),
        .executableTarget(name: "Nekote", dependencies: ["NekoteCore"]),
        .testTarget(name: "NekoteCoreTests", dependencies: ["NekoteCore"]),
        .testTarget(name: "NekoteTests", dependencies: ["Nekote", "NekoteCore"]),
    ],
    swiftLanguageModes: [.v5]
)
