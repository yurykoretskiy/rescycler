// swift-tools-version: 5.9
import PackageDescription
import Foundation

let vendor = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Vendor/KeyboardShortcuts")
let shortcuts: Package.Dependency = FileManager.default.fileExists(atPath: vendor.appendingPathComponent("Package.swift").path)
    ? .package(path: vendor.path)
    : .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", exact: "2.3.0")

let package = Package(
    name: "ResCycler",
    platforms: [.macOS(.v14)],
    dependencies: [
        shortcuts
    ],
    targets: [
        .executableTarget(
            name: "ResCycler",
            dependencies: [
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts")
            ],
            path: "Sources/ResCycler",
            resources: [
                .copy("Resources/displayplacer"),
                .copy("Resources/chrome-shortcuts.json"),
                .copy("Resources/symbolic-hotkey-labels.json"),
                .copy("Resources/MenuBarIcon.pdf")
            ]
        ),
        .testTarget(name: "ResCyclerTests", dependencies: ["ResCycler"], path: "Tests/ResCyclerTests")
    ]
)
