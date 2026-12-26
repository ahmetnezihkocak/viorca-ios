// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Viorca",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(name: "ViorcaCore", targets: ["Viorca"])
    ],
    targets: [
        .target(
            name: "Viorca",
            path: "Viorca/Sources"
        )
    ]
)
