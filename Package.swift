// swift-tools-version: 5.9

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "SafeStep",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "SafeStep",
            targets: ["AppModule"],
            bundleIdentifier: "com.yatish.SafeStep",
            teamIdentifier: "SRXDFVP64L",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .cloud),
            accentColor: .presetColor(.red),
            supportedDeviceFamilies: [
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait,
                .landscapeRight,
                .landscapeLeft,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ],
            capabilities: [
                .camera(purposeString: "SafeStep records video evidence automatically when SOS is triggered."),
                .microphone(purposeString: "SafeStep records audio alongside video during an SOS emergency."),
                .photoLibrary(purposeString: "SafeStep saves captured evidence photos to your photo library."),
                .locationWhenInUse(purposeString: "SafeStep uses your location to find safe routes and share your position in emergencies.")
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: ".",
            exclude: ["Assets.xcassets"],
            resources: [
                .process("Resources")
            ]
        )
    ],
    swiftLanguageVersions: [.version("6")]
)