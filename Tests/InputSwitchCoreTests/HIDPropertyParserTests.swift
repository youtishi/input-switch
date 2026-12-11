import XCTest
@testable import InputSwitchCore

final class HIDPropertyParserTests: XCTestCase {
    func testUniqueDeviceEmptyAndMappingOutputs() throws {
        for empty in ["(null)", "(\n)"] {
            let snapshot = try HIDPropertyParser.parse("RegistryID Key Value\n1000006a8 UserKeyMapping \(empty)")
            XCTAssertEqual(snapshot.registryID, "1000006a8")
            XCTAssertEqual(snapshot.mappings, [])
        }
        let output = "RegistryID Key Value\n1000006a8 UserKeyMapping (\n { HIDKeyboardModifierMappingSrc = 30064771129; HIDKeyboardModifierMappingDst = 30064771181; }\n)"
        XCTAssertEqual(try HIDPropertyParser.parse(output).mappings, [NativeCapsMapping.owned])
        XCTAssertThrowsError(try HIDPropertyParser.parse(""))
        XCTAssertThrowsError(try HIDPropertyParser.parse("RegistryID Key Value\n1 UserKeyMapping (null)\n2 UserKeyMapping (null)"))
        XCTAssertThrowsError(try HIDPropertyParser.parse("RegistryID Key Value\n1 UserKeyMapping nonsense"))
    }
}
