// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "toggle-ex-displays",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MonitorCore"),
        .executableTarget(
            name: "toggle-ex-displays",
            dependencies: ["MonitorCore"],
            linkerSettings: [
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
            ]
        ),
        .testTarget(name: "MonitorCoreTests", dependencies: ["MonitorCore"]),
    ],
    swiftLanguageModes: [.v5]
)
