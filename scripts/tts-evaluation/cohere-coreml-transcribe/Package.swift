// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CohereCoreMLTranscribe",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", revision: "4f2da071b5c4d2fd948676163fb55a4a78e5de3c")
    ],
    targets: [
        .executableTarget(
            name: "cohere-coreml-transcribe",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio")
            ]
        )
    ]
)
