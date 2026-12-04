// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "DemoKit",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
        .tvOS(.v18),
        .watchOS(.v11),
        .visionOS(.v2)
    ],
    products: [
        // The demo toolkit an app links: content authoring, demo session and gating, typed
        // screenshot scenarios, the launch descriptor and the "ready" marker.
        .library(
            name: "DemoKit",
            targets: ["DemoKit"]
        ),
        // The XCUITest side: runs a screenshot plan against the app. Linked by a UI test
        // bundle only, since it imports XCTest.
        .library(
            name: "DemoKitScreenshots",
            targets: ["DemoKitScreenshots"]
        ),
        // The host side: drives the simulators and xcodebuild from a macOS tool.
        .library(
            name: "DemoKitOrchestration",
            targets: ["DemoKitOrchestration"]
        ),
    ],
    targets: [
        .target(
            name: "DemoKit"
        ),
        .target(
            name: "DemoKitScreenshots",
            dependencies: ["DemoKit"]
        ),
        .target(
            name: "DemoKitOrchestration",
            dependencies: ["DemoKit"]
        ),
        .testTarget(
            name: "DemoKitTests",
            dependencies: ["DemoKit"]
        ),
    ]
)
