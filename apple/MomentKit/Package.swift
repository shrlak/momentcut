// swift-tools-version: 6.0
import PackageDescription

// The function code of Moment Cut. Nothing in here knows how a screen looks; screens live in ../MomentCut/Design and ../MomentCut/Screens.
// MomentEngine has no Apple-only code, so it also builds and is tested on Linux.
let package = Package(
    name: "MomentKit",
    defaultLocalization: "ko",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "MomentEngine", targets: ["MomentEngine"]),
        .library(name: "MomentServices", targets: ["MomentServices"]),
        .library(name: "MomentFeatures", targets: ["MomentFeatures"]),
    ],
    targets: [
        .target(name: "MomentEngine"),
        .target(name: "MomentServices", dependencies: ["MomentEngine"], resources: [.process("Resources")]),
        .target(name: "MomentFeatures", dependencies: ["MomentServices"]),
        .testTarget(name: "MomentServicesTests", dependencies: ["MomentServices"]),
        .testTarget(name: "MomentFeaturesTests", dependencies: ["MomentFeatures"]),
        .executableTarget(name: "engine-probe", dependencies: ["MomentEngine"], path: "Tools/engine-probe"),
    ],
    swiftLanguageModes: [.v5]
)
