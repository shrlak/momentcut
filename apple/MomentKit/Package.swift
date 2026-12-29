// swift-tools-version: 6.0
import PackageDescription

// The function code of Moment Cut. Nothing in here knows how a screen looks; screens live in ../MomentCut/Design and ../MomentCut/Screens.
// Everything but MomentPlatform (camera, drawing, Photos, StoreKit …) has no Apple-only code, so it also builds and is tested on Linux.

// Friends, remotes and guests connect with WebRTC (Google's code, built by stasel/WebRTC, under the BSD licence). It exists for Apple devices only,
// so Linux leaves it out. One fixed version: change it here on purpose, and run Tools/peer-check afterwards.
#if os(macOS)
let packages: [Package.Dependency] = [.package(url: "https://github.com/stasel/WebRTC.git", exact: "159.0.0")]
let connections: [Target.Dependency] = [.product(name: "WebRTC", package: "WebRTC")]
#else
let packages: [Package.Dependency] = []
let connections: [Target.Dependency] = []
#endif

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
    dependencies: packages,
    targets: [
        .target(name: "MomentEngine", exclude: ["README.md"]),
        .target(name: "MomentServices", dependencies: ["MomentEngine"], resources: [.process("Resources")]),
        .target(name: "MomentFeatures", dependencies: ["MomentServices"]),
        .target(name: "MomentPlatform", dependencies: ["MomentFeatures"] + connections),
        .testTarget(name: "MomentEngineTests", dependencies: ["MomentEngine", "MomentServices"]),
        .testTarget(name: "MomentServicesTests", dependencies: ["MomentServices"]),
        .testTarget(name: "MomentFeaturesTests", dependencies: ["MomentFeatures"]),
        .executableTarget(name: "engine-probe", dependencies: ["MomentEngine"], path: "Tools/engine-probe"),
        .executableTarget(name: "native-check", dependencies: ["MomentPlatform"], path: "Tools/native-check"),
        .executableTarget(name: "peer-check", dependencies: ["MomentPlatform"], path: "Tools/peer-check", exclude: ["page.html"]),
    ],
    swiftLanguageModes: [.v5]
)
