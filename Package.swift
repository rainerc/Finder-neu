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
    targets: [
        .executableTarget(
            name: "FinderErsatz",
            path: "Sources/FinderErsatz",
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist", "-Xlinker", infoPlist]),
            ]
        )
    ]
)
