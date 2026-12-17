// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Island",
    platforms: [.macOS("13.3")],
    products: [.executable(name: "Island", targets: ["Island"])],
    targets: [
        .executableTarget(name: "Island")
    ],
    swiftLanguageModes: [.v5]
)
