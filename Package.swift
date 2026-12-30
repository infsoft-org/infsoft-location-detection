// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "infsoft location_detection",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "location_detection",
            targets: ["location_detection"]
        ),
        // iOS only
        .library(
            name: "location_detection_ar",
            targets: ["location_detection_ar", "location_detection"]
        )
    ],
    targets: [
        .binaryTarget(
            name: "location_detection",
            url: "https://sdk.infsoft.com/apple/location_detection.2.0.0.xcframework.zip",
            checksum: "429511126688e309919a887f3e3a70c2cac32f71b5630ca83a9b7757d9e7bd87"
        ),
        .binaryTarget(
            name: "location_detection_ar",
            url: "https://sdk.infsoft.com/apple/location_detection_ar.2.0.0.xcframework.zip",
            checksum: "4d2cc92aa473bce5ee3d622b983891db9aeffad41fb50328792f6b499a0cd265"
        )
    ]
)
