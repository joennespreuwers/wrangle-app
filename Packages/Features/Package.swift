// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Features",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "Root", targets: ["Root"]),
        .executable(name: "mock-wrangled", targets: ["mock-wrangled"])
    ],
    dependencies: [
        .package(path: "../../Vendor/wrangle/macos/WrangleAPI")
    ],
    targets: [
        // Foundations
        .target(name: "Core", dependencies: ["WrangleAPI"]),
        .target(name: "Services", dependencies: ["Core"]),
        .target(name: "DesignSystem", dependencies: ["Core"]),
        .target(name: "Fixtures", dependencies: ["Core"]),

        // Features
        .target(name: "Offload", dependencies: ["DesignSystem", "Fixtures"]),
        .target(name: "JobDetail", dependencies: ["DesignSystem", "Fixtures"]),
        .target(name: "FolderCheck", dependencies: ["DesignSystem", "Fixtures"]),
        .target(name: "ClipSearch", dependencies: ["DesignSystem", "Fixtures"]),
        .target(name: "PresetList", dependencies: ["DesignSystem", "Fixtures"]),
        .target(name: "MenuBar", dependencies: ["DesignSystem", "Fixtures"]),
        .target(
            name: "Root",
            dependencies: ["ClipSearch", "FolderCheck", "JobDetail", "MenuBar", "Offload", "PresetList", "Services"]
        ),

        // Development tools: never part of the app
        .target(name: "MockDaemon", dependencies: ["WrangleAPI"]),
        .executableTarget(name: "mock-wrangled", dependencies: ["MockDaemon"]),

        // Tests
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
        .testTarget(name: "ServicesTests", dependencies: ["Services", "mock-wrangled"]),
        .testTarget(name: "OffloadTests", dependencies: ["Offload"]),
        .testTarget(name: "JobDetailTests", dependencies: ["JobDetail"]),
        .testTarget(name: "FolderCheckTests", dependencies: ["FolderCheck"]),
        .testTarget(name: "ClipSearchTests", dependencies: ["ClipSearch"]),
        .testTarget(name: "PresetListTests", dependencies: ["PresetList"]),
        .testTarget(name: "MenuBarTests", dependencies: ["MenuBar"]),
        .testTarget(name: "RootTests", dependencies: ["Root"])
    ],
    swiftLanguageModes: [.v6]
)
