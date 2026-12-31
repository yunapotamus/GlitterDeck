// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "GlitterDeckKit",
  platforms: [.macOS(.v15)],
  products: [
    .library(name: "GlitterCore", targets: ["GlitterCore"]),
    .library(name: "GloriousKit", targets: ["GloriousKit"]),
    .library(name: "SteelSeriesKit", targets: ["SteelSeriesKit"]),
  ],
  targets: [
    .target(name: "GlitterCore"),
    .target(name: "GloriousKit", dependencies: ["GlitterCore"]),
    .target(name: "SteelSeriesKit", dependencies: ["GlitterCore"]),
    .testTarget(name: "GlitterCoreTests", dependencies: ["GlitterCore"]),
    .testTarget(name: "GloriousKitTests", dependencies: ["GloriousKit", "GlitterCore"]),
    .testTarget(name: "SteelSeriesKitTests", dependencies: ["SteelSeriesKit", "GlitterCore"]),
  ]
)
