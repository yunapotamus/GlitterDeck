// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "GloriousKit",
  platforms: [.macOS(.v15)],
  products: [
    .library(name: "GloriousKit", targets: ["GloriousKit"]),
  ],
  targets: [
    .target(name: "GloriousKit"),
    .testTarget(name: "GloriousKitTests", dependencies: ["GloriousKit"]),
  ]
)
