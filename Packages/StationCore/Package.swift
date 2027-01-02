// swift-tools-version: 5.9
import PackageDescription

// The rules of the game, with no user interface, so they can be tested on any machine.
let package = Package(
    name: "StationCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "StationCore", targets: ["StationCore"]),
        .executable(name: "simcase", targets: ["simcase"]),
    ],
    targets: [
        .target(name: "StationCore", resources: [.copy("Resources/ludington-depth.bin"), .copy("Resources/ludington-depth.json"),
            .copy("Resources/littlecreek-depth.bin"), .copy("Resources/littlecreek-depth.json"), .copy("Resources/littlecreek-tide.bin"), .copy("Resources/littlecreek-tide.json"),
            .copy("Resources/marquette-depth.bin"), .copy("Resources/marquette-depth.json"), .copy("Resources/marquette-weeks.json"), .copy("Resources/marquette-days.json"),
            .copy("Resources/case-sheets.json"),
            .copy("Resources/ludington-marks.json"), .copy("Resources/marquette-marks.json"), .copy("Resources/littlecreek-marks.json"),
            .copy("Resources/ludington-buoys.json"), .copy("Resources/marquette-buoys.json"), .copy("Resources/littlecreek-buoys.json"),
            .copy("Resources/sanjuan-depth.bin"), .copy("Resources/sanjuan-depth.json"), .copy("Resources/sanjuan-marks.json"), .copy("Resources/sanjuan-buoys.json"), .copy("Resources/sanjuan-days.json"),
            .copy("Resources/falmouth-depth.bin"), .copy("Resources/falmouth-depth.json"), .copy("Resources/falmouth-marks.json"), .copy("Resources/falmouth-buoys.json"), .copy("Resources/falmouth-days.json"), .copy("Resources/falmouth-tide.bin"), .copy("Resources/falmouth-tide.json"),
            .copy("Resources/auckland-depth.bin"), .copy("Resources/auckland-depth.json"), .copy("Resources/auckland-marks.json"), .copy("Resources/auckland-buoys.json"), .copy("Resources/auckland-days.json"), .copy("Resources/auckland-tide.bin"), .copy("Resources/auckland-tide.json")]),
        .executableTarget(name: "simcase", dependencies: ["StationCore"]),
        .testTarget(name: "StationCoreTests", dependencies: ["StationCore"], resources: [.copy("Saves")]),
    ]
)
