// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CyIME",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "CyIME", targets: ["CyIME"]),
        .executable(name: "CyIMESmokeTest", targets: ["CyIMESmokeTest"])
    ],
    targets: [
        .target(
            name: "CLibrime",
            path: "Sources/CLibrime",
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("../../vendor/librime/include")
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-L", "vendor/librime/lib",
                    "-lrime.1",
                    "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks",
                    "-Xlinker", "-rpath", "-Xlinker", "@loader_path/../Frameworks"
                ])
            ]
        ),
        .target(
            name: "CCyimeCore",
            path: "Sources/CCyimeCore",
            publicHeadersPath: "include",
            linkerSettings: [
                .unsafeFlags([
                    "-L", "../../shared/core/target/release",
                    "-lcyime_core"
                ])
            ]
        ),
        .target(
            name: "CyIMECore",
            dependencies: ["CLibrime", "CCyimeCore"],
            path: "Sources/CyIMECore",
            linkerSettings: [
                .linkedFramework("Vision"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .executableTarget(
            name: "CyIME",
            dependencies: ["CyIMECore"],
            path: "Sources/CyIME",
            linkerSettings: [
                .linkedFramework("Cocoa"),
                .linkedFramework("InputMethodKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Speech"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Vision")
            ]
        ),
        .executableTarget(
            name: "CyIMESmokeTest",
            dependencies: ["CyIMECore"],
            path: "Sources/CyIMESmokeTest"
        )
    ]
)
