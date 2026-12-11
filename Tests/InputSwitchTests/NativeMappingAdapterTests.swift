import Foundation
import XCTest
@testable import InputSwitch
@testable import InputSwitchCore

final class NativeMappingAdapterTests: XCTestCase {
    func testBackendUsesOnlyExactMatchingAndPreservesPayload() throws {
        var calls: [[String]] = []
        let backend = HidutilMappingBackend { args in
            if !args.contains("--matching") { return "(null)" }
            calls.append(args)
            return "RegistryID Key Value\nabc UserKeyMapping (null)"
        }
        let binding = KeyboardBinding(vendorID: 0x1234, productID: 0x5678, locationID: 42)
        XCTAssertEqual(try backend.read(binding: binding).registryID, "abc")
        try backend.write(binding: binding, mappings: [NativeCapsMapping.owned])
        XCTAssertEqual(calls[0], ["property", "--matching", binding.matchingJSON, "--get", "UserKeyMapping"])
        XCTAssertEqual(Array(calls[1].prefix(4)), ["property", "--matching", binding.matchingJSON, "--set"])
        let data = try XCTUnwrap(calls[1].last?.data(using: .utf8))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: [[String: UInt64]]])
        XCTAssertEqual(json["UserKeyMapping"], [["HIDKeyboardModifierMappingSrc": 30064771129, "HIDKeyboardModifierMappingDst": 30064771181]])
    }
    func testNonemptyOrUnknownGlobalMappingFailsClosed() {
        for output in ["", "({ HIDKeyboardModifierMappingSrc = 1; HIDKeyboardModifierMappingDst = 2; })"] {
            let backend = HidutilMappingBackend { args in
                if args.contains("--matching") { return "RegistryID Key Value\nabc UserKeyMapping (null)" }
                return output
            }
            XCTAssertThrowsError(try backend.read(binding: KeyboardBinding(vendorID: 76, productID: 666, locationID: 1)))
        }
    }

}
