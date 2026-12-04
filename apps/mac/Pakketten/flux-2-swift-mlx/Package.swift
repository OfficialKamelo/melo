// swift-tools-version: 6.0
// flux-2-swift-mlx 2.1.0 (VincentGourbin, Apache-2.0, commit bf0834d), alleen de twee bibliotheken die Melo gebruikt.
// Waarom hier en niet van GitHub: 2.1.0 tot 2.4.0 bouwen niet tegen mlx-swift 0.32.3 (die Gemma via mlx-swift-lm 3.32.3
// nodig heeft; de optimizer-API veranderde), en 3.x zet mlx-swift vast op 0.31.6. Zie WIJZIGINGEN.md.
import PackageDescription

let package = Package(
    name: "Flux2Swift",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "FluxTextEncoders", targets: ["FluxTextEncoders"]),
        .library(name: "Flux2Core", targets: ["Flux2Core"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ml-explore/mlx-swift", from: "0.30.2"),
        .package(url: "https://github.com/huggingface/swift-transformers", from: "1.1.6"),
    ],
    targets: [
        .target(
            name: "FluxTextEncoders",
            dependencies: [
                .product(name: "MLX", package: "mlx-swift"),
                .product(name: "MLXNN", package: "mlx-swift"),
                .product(name: "MLXRandom", package: "mlx-swift"),
                .product(name: "MLXFast", package: "mlx-swift"),
                .product(name: "Transformers", package: "swift-transformers"),
            ]
        ),
        .target(
            name: "Flux2Core",
            dependencies: [
                "FluxTextEncoders",
                .product(name: "MLX", package: "mlx-swift"),
                .product(name: "MLXNN", package: "mlx-swift"),
                .product(name: "MLXRandom", package: "mlx-swift"),
                .product(name: "MLXFast", package: "mlx-swift"),
                .product(name: "MLXOptimizers", package: "mlx-swift"),
                .product(name: "Transformers", package: "swift-transformers"),
            ]
        ),
    ]
)
