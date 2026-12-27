// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SpacesCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "SpacesCore", targets: ["SpacesCore"])],
    targets: [
        .target(name: "SpacesCore"),
        .testTarget(name: "SpacesCoreTests", dependencies: ["SpacesCore"])
    ]
)
