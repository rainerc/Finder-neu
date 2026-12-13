// swift-tools-version: 6.0
import PackageDescription
import Foundation

// Info.plist wird in die ausführbare Datei eingebettet, damit auch `swift run`
// die Berechtigung „Lokales Netzwerk“ (Bonjour-Suche nach Servern) erhält.
let infoPlist = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .appendingPathComponent("Support/Info.plist")
    .path

let package = Package(
    name: "FinderErsatz",
    // Mindestversion macOS 14 (Sonoma): darunter fehlt @Observable, das die ganze App nutzt.
    // APIs ab macOS 15 (TextSelection, modifierKeyAlternate) sind per #available abgesichert.
    platforms: [.macOS(.v14)],
    dependencies: [
        // Updates der direkten Version (nicht im App-Store-Ziel). Mit Rainer abgestimmt (Aufgabe 5, 13.12.2026).
        // Feste Version, damit ein Neubau nicht unbemerkt eine neue Sparkle-Version mitbringt.
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
    ],
    targets: [
        .executableTarget(
            name: "FinderErsatz",
            dependencies: [
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            path: "Sources/FinderErsatz",
            linkerSettings: [
                // Sparkle.framework liegt in der .app unter Contents/Frameworks (build-app.sh kopiert es dorthin)
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
                .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist", "-Xlinker", infoPlist]),
            ]
        )
    ]
)
