// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NotNotepad",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "NotepadCore"),
        .executableTarget(name: "NotNotepad", dependencies: ["NotepadCore"]),
        .testTarget(name: "NotepadCoreTests", dependencies: ["NotepadCore"]),
    ],
    swiftLanguageModes: [.v5]
)
