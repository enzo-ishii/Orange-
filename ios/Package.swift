// swift-tools-version: 6.0
// Usado pelo xtool (compila e instala no iPhone a partir do Windows/WSL ou Linux).
// No Mac, o project.yml (XcodeGen) gera o projeto do Xcode com os mesmos arquivos.
import PackageDescription

let package = Package(
    name: "OrangeApp",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OrangeApp", targets: ["OrangeApp"]),
    ],
    targets: [
        .target(
            name: "OrangeApp",
            path: "OrangeApp",
            exclude: ["Resources", "Features/Admin/LEIA-ME.md"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
