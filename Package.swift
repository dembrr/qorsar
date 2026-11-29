// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Qorsar",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Qorsar",
            path: "Sources/Qorsar",
            linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("Carbon")]
        )
    ]
)
