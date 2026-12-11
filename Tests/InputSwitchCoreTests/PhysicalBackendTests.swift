import XCTest
@testable import InputSwitchCore
final class PhysicalBackendTests: XCTestCase {
    func testEveryWriteRequiresUniquePhysicalServiceAndMatchingRegistry() throws {
        let physical = KeyboardCandidate(vendor: 1, product: 2, location: 3, name: "Keyboard", transport: "USB", isHIDDevice: true, serial: "known")
        let base = MemoryHIDBackend()
        var devices: [KeyboardService] = []
        let backend = PhysicalMappingBackend(backend: base, inventory: { devices })
        XCTAssertThrowsError(try backend.write(binding: physical.binding, mappings: []))
        XCTAssertEqual(base.writes, 0)
        devices = [KeyboardService(candidate: physical, registryID: "abc")]
        try backend.write(binding: physical.binding, mappings: [])
        XCTAssertEqual(base.writes, 1)
        devices.append(devices[0])
        XCTAssertThrowsError(try backend.read(binding: physical.binding))
        devices = [KeyboardService(candidate: physical, registryID: "def")]
        XCTAssertThrowsError(try backend.write(binding: physical.binding, mappings: []))
        XCTAssertEqual(base.writes, 1)
    }
}
