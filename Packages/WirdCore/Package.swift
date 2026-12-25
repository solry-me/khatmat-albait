// swift-tools-version:5.9
// WirdCore: everything in ختمة البيت that isn't UI. It builds and tests on Linux too:
//   docker run --rm -v "$PWD":/w -w /w/Packages/WirdCore swift:6.2-noble swift test
import PackageDescription

let package = Package(
    name: "WirdCore",
    defaultLocalization: "ar",
    platforms: [.iOS("18.0"), .macOS(.v14)],
    products: [
        .library(name: "WirdCore", targets: ["WirdCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/batoulapps/adhan-swift", from: "1.4.0"),
    ],
    targets: [
        .target(
            name: "WirdCore",
            dependencies: [.product(name: "Adhan", package: "adhan-swift")],
            resources: [
                .copy("Resources/quran-uthmani.txt"),
                .copy("Resources/quran-meta.json"),
            ]
        ),
        // Among the tests are links to the files of `Shared` that decide when the lock holds: the lock's extensions compile
        // them without this package, and nothing else can try them here.
        .testTarget(name: "WirdCoreTests", dependencies: ["WirdCore"], swiftSettings: [.define("LOCK")]),
    ]
)
