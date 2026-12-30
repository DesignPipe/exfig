// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

// MARK: - Conditional Dependencies

var packageDependencies: [Package.Dependency] = [
    .package(url: "https://github.com/apple/swift-collections", from: "1.7.0"),
    .package(url: "https://github.com/apple/swift-argument-parser", from: "1.8.0"),
    .package(url: "https://github.com/apple/swift-log.git", from: "1.6.0"),
    .package(url: "https://github.com/huggingface/swift-jinja.git", from: "3.4.0"),
    .package(url: "https://github.com/pointfreeco/swift-custom-dump", from: "1.7.0"),

    .package(url: "https://github.com/the-swift-collective/libwebp.git", from: "1.4.2"),
    .package(url: "https://github.com/the-swift-collective/libpng.git", from: "1.6.46"),
    .package(url: "https://github.com/tuist/Noora", from: "0.57.9"),
    // swift-docc-plugin added conditionally below (not available on Windows)
    .package(url: "https://github.com/alexey1312/swift-resvg.git", exact: "0.51.0"),
    .package(url: "https://github.com/mattt/swift-yyjson", from: "0.6.1"),
    // pkl-swift 0.9 to 0.11 do not compile on Windows (`FileHandle.fileDescriptor`).
    // apple/pkl-swift#194 fixed this, but 0.11.0 moved the code and the error came back.
    // Stay on 0.8.x until a release compiles on Windows.
    .package(url: "https://github.com/apple/pkl-swift", .upToNextMinor(from: "0.8.2")),
    .package(url: "https://github.com/DesignPipe/swift-svgkit.git", from: "0.3.0"),
    // TODO: point back to DesignPipe/swift-figma-api after the release with FigmaCredential.
    .package(
        url: "https://github.com/StanislavPlotnikov-inDriver/swift-figma-api.git",
        revision: "be5932d410363bf25ae9c2367847fe4e94ab3828"
    ),
    .package(url: "https://github.com/DesignPipe/swift-penpot-api.git", from: "0.1.1"),
]

var exfigCLIDependencies: [Target.Dependency] = [
    .product(name: "FigmaAPI", package: "swift-figma-api"),
    .product(name: "PenpotAPI", package: "swift-penpot-api"),
    "ExFigCore",
    "ExFigConfig",
    "XcodeExport",
    "AndroidExport",
    "FlutterExport",
    "WebExport",
    .product(name: "SVGKit", package: "swift-svgkit"),
    "ExFig-iOS",
    "ExFig-Android",
    "ExFig-Flutter",
    "ExFig-Web",
    .product(name: "Resvg", package: "swift-resvg"),
    .product(name: "ArgumentParser", package: "swift-argument-parser"),
    .product(name: "Logging", package: "swift-log"),

    .product(name: "WebP", package: "libwebp"),
    .product(name: "LibPNG", package: "libpng"),
    .product(name: "Noora", package: "Noora"),
]

// XcodeProj, MCP SDK, and DocC plugin are not available on Windows
// (XcodeProj depends on PathKit/Darwin APIs, MCP SDK depends on swift-nio, DocC plugin uses unsupported snippet APIs)
#if !os(Windows)
    packageDependencies.append(
        .package(url: "https://github.com/tuist/XcodeProj.git", from: "9.17.8")
    )
    packageDependencies.append(
        .package(url: "https://github.com/modelcontextprotocol/swift-sdk.git", from: "1.0.0")
    )
    exfigCLIDependencies.append(
        .product(name: "XcodeProj", package: "XcodeProj")
    )
    exfigCLIDependencies.append(
        .product(name: "MCP", package: "swift-sdk")
    )
    packageDependencies.append(
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.5.0")
    )
#endif

// MARK: - Package

let package = Package(
    name: "exfig",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .executable(name: "exfig", targets: ["ExFigCLI"]),
    ],
    dependencies: packageDependencies,
    targets: [
        // Main target
        .executableTarget(
            name: "ExFigCLI",
            dependencies: exfigCLIDependencies,
            exclude: ["CLAUDE.md", "AGENTS.md"],
            resources: [
                .copy("Resources/Schemas/"),
                .copy("Resources/Guides/"),
            ]
        ),

        // Shared target
        .target(
            name: "ExFigCore",
            dependencies: [
                .product(name: "YYJSON", package: "swift-yyjson"),
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"]
        ),

        // PKL configuration and shared config types
        .target(
            name: "ExFigConfig",
            dependencies: [
                "ExFigCore",
                .product(name: "PklSwift", package: "pkl-swift"),
                .product(name: "MessagePack", package: "pkl-swift"),
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"]
        ),

        // Shared Jinja template rendering utilities
        .target(
            name: "JinjaSupport",
            dependencies: [
                .product(name: "Jinja", package: "swift-jinja"),
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"]
        ),

        // Exports resources to Xcode project
        .target(
            name: "XcodeExport",
            dependencies: [
                "ExFigCore",
                "JinjaSupport",
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"],
            resources: [
                .copy("Resources/"),
            ]
        ),

        // Exports resources to Android project
        .target(
            name: "AndroidExport",
            dependencies: [
                "ExFigCore",
                .product(name: "SVGKit", package: "swift-svgkit"),
                "JinjaSupport",
                .product(name: "OrderedCollections", package: "swift-collections"),
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"],
            resources: [
                .copy("Resources/"),
            ]
        ),

        // Exports resources to Flutter project
        .target(
            name: "FlutterExport",
            dependencies: [
                "ExFigCore",
                "JinjaSupport",
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"],
            resources: [
                .copy("Resources/"),
            ]
        ),

        // Exports resources to Web/React project
        .target(
            name: "WebExport",
            dependencies: [
                "ExFigCore",
                "JinjaSupport",
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"],
            resources: [
                .copy("Resources/"),
            ]
        ),

        // MARK: - Platform Plugins

        // iOS platform plugin
        .target(
            name: "ExFig-iOS",
            dependencies: [
                "ExFigCore",
                "ExFigConfig",
                "XcodeExport",
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"]
        ),

        // Android platform plugin
        .target(
            name: "ExFig-Android",
            dependencies: [
                "ExFigCore",
                "ExFigConfig",
                "AndroidExport",
                .product(name: "SVGKit", package: "swift-svgkit"),
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"]
        ),

        // Flutter platform plugin
        .target(
            name: "ExFig-Flutter",
            dependencies: [
                "ExFigCore",
                "ExFigConfig",
                "FlutterExport",
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"]
        ),

        // Web platform plugin
        .target(
            name: "ExFig-Web",
            dependencies: [
                "ExFigCore",
                "ExFigConfig",
                "WebExport",
            ],
            exclude: ["CLAUDE.md", "AGENTS.md"]
        ),

        // MARK: - Tests

        .testTarget(
            name: "ExFigTests",
            dependencies: [
                "ExFigCLI",
                .product(name: "FigmaAPI", package: "swift-figma-api"),
                .product(name: "SVGKit", package: "swift-svgkit"),
                "ExFig-Flutter",
                "ExFig-Web",
                .product(name: "CustomDump", package: "swift-custom-dump"),
                .product(name: "LibPNG", package: "libpng"),
            ],
            resources: [
                .copy("Fixtures/"),
            ]
        ),
        .testTarget(
            name: "JinjaSupportTests",
            dependencies: ["JinjaSupport"]
        ),
        .testTarget(
            name: "ExFigCoreTests",
            dependencies: [
                "ExFigCore",
                .product(name: "CustomDump", package: "swift-custom-dump"),
            ]
        ),
        .testTarget(
            name: "XcodeExportTests",
            dependencies: [
                "XcodeExport",
                .product(name: "CustomDump", package: "swift-custom-dump"),
            ]
        ),
        .testTarget(
            name: "AndroidExportTests",
            dependencies: [
                "AndroidExport",
                .product(name: "CustomDump", package: "swift-custom-dump"),
                .product(name: "OrderedCollections", package: "swift-collections"),
            ]
        ),
        .testTarget(
            name: "FlutterExportTests",
            dependencies: [
                "FlutterExport", .product(name: "CustomDump", package: "swift-custom-dump"),
            ]
        ),
        .testTarget(
            name: "WebExportTests",
            dependencies: [
                "WebExport", .product(name: "CustomDump", package: "swift-custom-dump"),
            ]
        ),

        // MARK: - Plugin Tests

        .testTarget(
            name: "ExFig-iOSTests",
            dependencies: [
                "ExFig-iOS",
                "ExFigCore",
                .product(name: "CustomDump", package: "swift-custom-dump"),
            ]
        ),
        .testTarget(
            name: "ExFig-AndroidTests",
            dependencies: [
                "ExFig-Android",
                "ExFigCore",
                .product(name: "CustomDump", package: "swift-custom-dump"),
            ]
        ),
        .testTarget(
            name: "ExFig-FlutterTests",
            dependencies: [
                "ExFig-Flutter",
                "ExFigCore",
                .product(name: "CustomDump", package: "swift-custom-dump"),
            ]
        ),
        .testTarget(
            name: "ExFig-WebTests",
            dependencies: [
                "ExFig-Web",
                "ExFigCore",
                .product(name: "CustomDump", package: "swift-custom-dump"),
            ]
        ),
    ]
)
