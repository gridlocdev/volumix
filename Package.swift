// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Volumix",
    // macOS 15 for Synchronization.Atomic; process taps themselves need 14.2.
    platforms: [.macOS(.v15)],
    targets: [
        // Volume math, app grouping and the real-time gain renderer. No AppKit, so it can be unit tested.
        .target(name: "VolumixCore", path: "Sources/VolumixCore"),
        .executableTarget(
            name: "Volumix",
            dependencies: ["VolumixCore"],
            path: "Sources/Volumix"
        ),
        .testTarget(
            name: "VolumixCoreTests",
            dependencies: ["VolumixCore"],
            path: "Tests/VolumixCoreTests"
        ),
    ]
)
