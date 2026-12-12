// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "XiYu",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "XiYuCore"),
        .executableTarget(name: "XiYuApp", dependencies: ["XiYuCore"]),
        .executableTarget(name: "XiYuCoreTests", dependencies: ["XiYuCore"], path: "Tests/XiYuCoreTests")
    ]
)
