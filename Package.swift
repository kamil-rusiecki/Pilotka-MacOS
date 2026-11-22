// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Pilotka",
    platforms: [.macOS("15.0")],
    targets: [
        .executableTarget(
            name: "Pilotka",
            path: "Sources/Pilotka"
        )
    ]
)
