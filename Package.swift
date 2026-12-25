// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "yaml",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "YAML", targets: ["YAML"]),
        .library(name: "YAML Standard Library Integration", targets: ["YAML Standard Library Integration"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
        .package(
            url: "https://github.com/rule-codes/graph",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/lexer",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/index",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/tagged",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/text", branch: "main"),
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
    ],
    targets: [
        .target(
            name: "YAML",
            dependencies: [
                .product(name: "Graph", package: "graph"),
                .product(name: "Lexer", package: "lexer"),
                .product(name: "Index", package: "index"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Text", package: "text"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Product Macro", package: "product"),
            ],
            path: "Sources/YAML"
        ),
        .target(
            name: "YAML Standard Library Integration",
            dependencies: [
                .target(name: "YAML"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Lexer", package: "lexer"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Text", package: "text"),
            ]
        ),
        .testTarget(
            name: "YAML Tests",
            dependencies: [
                .target(name: "YAML"),
                .target(name: "YAML Standard Library Integration"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Lexer", package: "lexer"),
                .product(name: "Text", package: "text"),
            ],
            path: "Tests/YAML Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
