// swift-tools-version: 6.0
import PackageDescription

// The function code of Moment Cut. Nothing in here knows how a screen looks; screens live in ../MomentCut/Design and ../MomentCut/Screens.
// Everything but MomentPlatform (camera, drawing, Photos, StoreKit …) has no Apple-only code, so it also builds and is tested on Linux.
let package = Package(
    name: "MomentKit",
    defaultLocalization: "ko",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "MomentEngine", targets: ["MomentEngine"]),
        .library(name: "MomentServices", targets: ["MomentServices"]),
        .library(name: "MomentFeatures", targets: ["MomentFeatures"]),
        .library(name: "MomentPlatform", targets: ["MomentPlatform"]),
    ],
    targets: [
        .target(name: "MomentEngine", exclude: ["README.md"]),
        .target(name: "MomentServices", dependencies: ["MomentEngine"], resources: [.process("Resources")]),
        .target(name: "MomentFeatures", dependencies: ["MomentServices"]),
        .target(name: "MomentPlatform", dependencies: ["MomentFeatures"]),
        .testTarget(name: "MomentEngineTests", dependencies: ["MomentEngine", "MomentServices"]),
        .testTarget(name: "MomentServicesTests", dependencies: ["MomentServices"]),
        .testTarget(name: "MomentFeaturesTests", dependencies: ["MomentFeatures"]),
        .executableTarget(name: "engine-probe", dependencies: ["MomentEngine"], path: "Tools/engine-probe"),
        .executableTarget(name: "native-check", dependencies: ["MomentPlatform"], path: "Tools/native-check"),
    ],
    swiftLanguageModes: [.v5]
)
