// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "InputSwitch", platforms: [.macOS(.v13)], products: [
    .executable(name: "InputSwitch", targets: ["InputSwitch"])
], targets: [
    .target(name: "InputSwitchCore"),
    .executableTarget(name: "InputSwitch", dependencies: ["InputSwitchCore"], linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("IOKit"), .linkedFramework("ServiceManagement")]),
    .testTarget(name: "InputSwitchCoreTests", dependencies: ["InputSwitchCore"]),
    .testTarget(name: "InputSwitchTests", dependencies: ["InputSwitch"])
])
