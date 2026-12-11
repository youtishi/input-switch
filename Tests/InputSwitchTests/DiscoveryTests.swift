import XCTest
@testable import InputSwitch
final class DiscoveryTests: XCTestCase {
    func testAbsentRegistryIDReturnsFalseUsingMacOSIOKit() throws {
        // The live IOKit call must distinguish a successful lookup with no matching service.
        XCTAssertFalse(try KeyboardDiscovery.isRegistryPresent(String(UInt64.max, radix: 16)))
    }

    func testEmptyOrInvalidRegistryIDIsNeverTreatedAsDisconnected() {
        for invalid in ["", "0", "not-an-id"] {
            XCTAssertThrowsError(try KeyboardDiscovery.isRegistryPresent(invalid))
        }
    }

    func testOnlyKeyboardUsageAndPhysicalAncestorAreEligible() {
        let props: [String: Any] = ["VendorID": 76, "ProductID": 666, "LocationID": 123, "Product": "Keyboard", "Transport": "Bluetooth", "SerialNumber": "sample", "PrimaryUsagePage": 1, "PrimaryUsage": 6]
        let real = KeyboardDiscovery.decode(props, registryID: 42, physicalAncestor: true)
        XCTAssertEqual(real?.registryID, "2a")
        XCTAssertEqual(real?.candidate.serial, "sample")
        XCTAssertFalse(KeyboardDiscovery.decode(props, registryID: 42, physicalAncestor: false)!.candidate.isHIDDevice)
        var other = props; other["PrimaryUsage"] = 11
        XCTAssertNil(KeyboardDiscovery.decode(other, registryID: 43, physicalAncestor: true))
    }
}
