import XCTest
@testable import InputSwitchCore
final class KeyboardCandidateTests: XCTestCase {
    func testWithoutSerialBindingCannotFollowAnotherRegistryInstance() {
        let a = KeyboardCandidate(vendor: 1, product: 2, location: 3, name: "Keyboard", transport: "USB", isHIDDevice: true, registryID: "aaa", bootID: "boot1")
        let b = KeyboardCandidate(vendor: 1, product: 2, location: 3, name: "Keyboard", transport: "USB", isHIDDevice: true, registryID: "bbb", bootID: "boot1")
        XCTAssertNotEqual(a.binding, b.binding)
        XCTAssertEqual(a.binding.instanceID, "aaa")
        XCTAssertEqual(a.binding.bootID, "boot1")
        XCTAssertTrue(KeyboardCandidate.selectable([a, b]).isEmpty)
        let serial = KeyboardCandidate(vendor: 1, product: 2, location: 3, name: "Keyboard", transport: "USB", isHIDDevice: true, serial: "stable", registryID: "aaa", bootID: "boot1")
        XCTAssertNil(serial.binding.instanceID)
    }
    func testBindingRetainsSerialAndEscapesMatchingJSON() throws {
        let key = KeyboardCandidate(vendor: 1, product: 2, location: 3, name: "Keyboard", transport: "USB", isHIDDevice: true, serial: "serial\"x")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(key.binding.matchingJSON.utf8)) as? [String: Any])
        XCTAssertEqual(json["SerialNumber"] as? String, "serial\"x")
        XCTAssertEqual(json["Transport"] as? String, "USB")
        XCTAssertEqual(key.binding.serial, "serial\"x")
    }
    func testRejectsUniversalControlPeerAndAmbiguousPhysicalMatch() throws {
        let real = KeyboardCandidate(vendor: 76, product: 666, location: 99, name: "Magic Keyboard", transport: "Bluetooth", isHIDDevice: true, serial: "known")
        let peer = KeyboardCandidate(vendor: 76, product: 666, location: 0, name: "V-Magic Keyboard", transport: "Bluetooth", isHIDDevice: false)
        XCTAssertEqual(KeyboardCandidate.selectable([real, peer]), [real])
        XCTAssertTrue(KeyboardCandidate.selectable([real, real]).isEmpty)
        XCTAssertTrue(KeyboardCandidate.selectable([KeyboardCandidate(vendor: 76, product: 666, location: 99, name: "V-Keyboard", transport: "Bluetooth", isHIDDevice: true)]).isEmpty)
    }
}
