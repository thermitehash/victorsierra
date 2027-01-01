// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "prev", dependencies: [.package(path: "../../../Packages/StationCore")], targets: [.executableTarget(name: "prev", dependencies: [.product(name: "StationCore", package: "StationCore")])])
