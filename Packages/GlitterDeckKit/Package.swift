// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "GlitterDeckKit",
  platforms: [.macOS(.v15)],
  products: [
    .library(name: "GlitterDeckKit", targets: ["GlitterDeckKit"]),
  ],
  targets: [
    .target(name: "GlitterDeckKit"),
    .testTarget(name: "GlitterDeckKitTests", dependencies: ["GlitterDeckKit"]),
  ]
)
