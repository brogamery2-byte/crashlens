// swift-tools-version: 5.9
import PackageDescription

// Hosts the unit tests for the app's Foundation-only logic (analyzer, AI helpers, offline answer writer).
// The iOS app itself is built from ios/App/App.xcodeproj; this package compiles the same source files on macOS.
let package = Package(
    name: "CrashLensCore",
    defaultLocalization: "en",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "CrashLensCore",
            path: "App/App",
            exclude: [
                "App.swift",
                "AppModel.swift",
                "ContentView.swift",
                "HistoryView.swift",
                "OnDeviceAI.swift",
                "LocalLLM.swift",
                "LocalModelStore.swift",
                "ResultView.swift",
                "SettingsView.swift",
                "Theme.swift",
                "Assets.xcassets",
                "Base.lproj",
                "Info.plist",
            ]
        ),
        .testTarget(
            name: "CrashLensTests",
            dependencies: ["CrashLensCore"],
            path: "Tests/CrashLensTests",
            resources: [.copy("parity-fixtures.json")]
        ),
    ]
)
