// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ZIME",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "ZIME", targets: ["ZIME"]),
        .executable(name: "ZIMESmokeTest", targets: ["ZIMESmokeTest"])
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
            name: "CZimeCore",
            path: "Sources/CZimeCore",
            publicHeadersPath: "include",
            linkerSettings: [
                .unsafeFlags([
                    "-L", "../../shared/core/target/release",
                    "-lzime_core"
                ])
            ]
        ),
        .target(
            name: "ZIMECore",
            dependencies: ["CLibrime", "CZimeCore"],
            path: "Sources/ZIMECore",
            linkerSettings: [
                .linkedFramework("Vision"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .executableTarget(
            name: "ZIME",
            dependencies: ["ZIMECore"],
            path: "Sources/ZIME",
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
            name: "ZIMESmokeTest",
            dependencies: ["ZIMECore"],
            path: "Sources/ZIMESmokeTest"
        )
    ]
)
