// swift-tools-version: 6.0
// Derby for Mac. Build the app with ./build.sh (wraps `swift build` into Derby.app).
import PackageDescription

let package = Package(
    name: "Derby",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Derby", path: "Sources/Derby"),
    ],
    swiftLanguageModes: [.v5]
)
