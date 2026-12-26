// swift-tools-version: 6.0
import PackageDescription
import Foundation

let pairingLibraryPath = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("pairing-core/target/release").path

let package = Package(
    name: "HMTrans",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .executable(name: "hmtrans", targets: ["HMTransCLI"]),
        .executable(name: "HMTransMac", targets: ["HMTransMacApp"])
    ],
    targets: [
        .target(
            name: "CHMTransPairing",
            path: "Sources/CHMTransPairing",
            publicHeadersPath: "include",
            linkerSettings: [.unsafeFlags(["-L", pairingLibraryPath]),
                             .linkedLibrary("hmtrans_pairing"), .linkedFramework("Security")]
        ),
        .target(
            name: "HMTransCore", dependencies: ["CHMTransPairing"],
            path: "Sources/HMTransCore"
        ),
        .executableTarget(
            name: "HMTransCLI",
            dependencies: ["HMTransCore"],
            path: "Sources/HMTransMacCLI"
        ),
        .executableTarget(
            name: "HMTransMacApp",
            dependencies: ["HMTransCore"],
            path: "Sources/HMTransMacApp",
            resources: [
                .process("Resources")
            ],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreLocation"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("Network"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("SystemConfiguration"),
                .linkedFramework("VideoToolbox")
            ]
        ),
        .testTarget(
            name: "HMTransCoreTests",
            dependencies: ["HMTransCore"],
            path: "Tests/HMTransCoreTests"
        ),
        .testTarget(
            name: "HMTransMacAppTests",
            dependencies: ["HMTransCore", "HMTransMacApp"],
            path: "Tests/HMTransMacAppTests"
        )
    ]
)
