// swift-tools-version: 6.0
import Foundation
import PackageDescription

// scripts/build-musicindex-ffi.sh writes the binary target of the binding (musicindex ADR 0117 R-CORE-7).
let artifactBundle = "Vendor/musicindex-ffi/musicindex_ffiFFI.artifactbundle"
#if os(macOS)
// Xcode documents an XCFramework for a binary target. The TestFlight build uses it (ADR 0059 item 9).
// The xcodebuild of x86sim on Linux also reads this file as macOS. There, the script makes only the artifact bundle.
let bindingPath = FileManager.default.fileExists(atPath: "\(Context.packageDirectory)/\(artifactBundle)")
    ? artifactBundle
    : "Vendor/musicindex-ffi/musicindex_ffiFFI.xcframework"
#else
let bindingPath = artifactBundle
#endif

let package = Package(
    name: "Rainbrook",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "Rainbrook", targets: ["Rainbrook"]),
        // Rainbrook.xcodeproj links these three products and compiles the files of Rainbrook/ itself.
        .library(name: "RainbrookCore", targets: ["RainbrookCore"]),
        .library(name: "MusicIndexFFI", targets: ["MusicIndexFFI"]),
        .library(name: "RainbrookBuildValues", targets: ["RainbrookBuildValues"])
    ],
    targets: [
        .target(
            name: "Rainbrook",
            dependencies: ["RainbrookCore", "RainbrookBuildValues"],
            path: "Rainbrook",
            exclude: [
                "AppShortcuts.xcstrings",
                "Assets.xcassets",
                "Core",
                "Info.plist",
                "InfoPlist.xcstrings",
                "Localizable.xcstrings",
                "PrivacyInfo.xcprivacy",
                "chime.wav"
            ]
        ),
        .target(
            name: "RainbrookCore",
            dependencies: ["MusicIndexFFI"],
            path: "Rainbrook/Core"
        ),
        // musicindex ADR 0117 R-CORE-7: the binding of musicindex-lib. scripts/build-musicindex-ffi.sh writes Vendor/.
        .binaryTarget(
            name: "musicindex_ffiFFI",
            path: bindingPath
        ),
        .target(
            name: "MusicIndexFFI",
            dependencies: ["musicindex_ffiFFI"],
            path: "Vendor/musicindex-ffi/MusicIndexFFI"
        ),
        // musicindex ADR 0083 R-VERSION-1: the git revision and the build time of the app.
        .target(
            name: "RainbrookBuildValues",
            path: "Tools/RainbrookBuildValues",
            plugins: ["BuildValuesPlugin"]
        ),
        // The plugin runs scripts/write-build-values.sh with /bin/sh. It has no compiled tool, because Swift Build
        // compiles a host tool with the Darwin resource folder when it builds for iOS on Linux.
        .plugin(
            name: "BuildValuesPlugin",
            capability: .buildTool(),
            path: "Plugins/BuildValuesPlugin"
        ),
        .testTarget(
            name: "RainbrookCoreTests",
            dependencies: ["RainbrookCore"],
            path: "Tests/RainbrookCoreTests",
            resources: [.copy("Vectors"), .copy("Fixtures")]
        )
    ],
    swiftLanguageModes: [.v6]
)
