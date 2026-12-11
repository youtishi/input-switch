import XCTest
final class PackageBoundaryTests: XCTestCase {
    func testPackageHasIndependentIdentityAndNoInheritedDeviceOrNetworkConfig() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: root.appendingPathComponent("Resources/Info.plist")), format: nil) as? [String: Any])
        XCTAssertEqual(plist["CFBundleIdentifier"] as? String, "top.nibbin.InputSwitch")
        XCTAssertEqual(plist["CFBundleShortVersionString"] as? String, "1.0.0")
        XCTAssertEqual(plist["CFBundleIconFile"] as? String, "AppIcon")
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("Resources/AppIcon.swift").path))
        XCTAssertEqual(plist["LSUIElement"] as? Bool, true)
        for key in ["NSBonjourServices", "NSLocalNetworkUsageDescription", "NSInputMonitoringUsageDescription", "SUFeedURL"] { XCTAssertNil(plist[key]) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("Resources/KeyboardBinding.json").path))
        let app = try String(contentsOf: root.appendingPathComponent("Sources/InputSwitch/AppDelegate.swift"))
        XCTAssertTrue(app.contains("Application Support/Input Switch"))
        XCTAssertNil(app.range(of: #"\bMac20[0-9]{2}\b"#, options: .regularExpression))
    }
}
