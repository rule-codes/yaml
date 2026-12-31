// swift-tools-version: 6.4

// The fuzz targets of this package, in a package of their own so that no user of it resolves or builds them. The
// shared CI workflow of rule-codes/.github builds and runs every target under Sources, with the address sanitizer
// and libFuzzer, from the seeds in Fixtures/<target>.

import PackageDescription

let names = ["Fuzz YAML", "Fuzz YAML Graph"]

let package = Package(
    name: "fuzz",
    platforms: [.macOS(.v27)],
    dependencies: [
        .package(path: "../.."),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/lexer", branch: "main"),
        .package(url: "https://github.com/rule-codes/text", branch: "main"),
        .package(url: "https://github.com/rule-codes/memory", branch: "main"),
    ],
    targets: [
        .target(
            name: "Fuzz Support",
            dependencies: [
                .product(name: "YAML", package: "yaml"),
                .product(name: "Lexer", package: "lexer"),
                .product(name: "Text", package: "text"),
            ],
            path: "Support"
        )
    ] + names.map { name in
        .executableTarget(
            name: name,
            dependencies: [
                "Fuzz Support",
                .product(name: "Memory Peak Test Support", package: "memory"),
                .product(name: "YAML", package: "yaml"),
                .product(name: "Byte", package: "byte"),
            ],
            path: "Sources/\(name)",
            // libFuzzer holds main; the target gives it LLVMFuzzerTestOneInput. It is linked here and not by
            // `swift build --sanitize=fuzzer`, which also links it into the macro plugins of the build.
            swiftSettings: [.unsafeFlags(["-parse-as-library"])],
            linkerSettings: [.unsafeFlags(["-sanitize=fuzzer"])]
        )
    },
    swiftLanguageModes: [.v6]
)
