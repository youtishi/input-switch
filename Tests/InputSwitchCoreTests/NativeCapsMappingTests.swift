import XCTest
@testable import InputSwitchCore

final class NativeCapsMappingTests: XCTestCase {
    func testAppendOwnedMappingPreservesExistingMapping() throws {
        let other = HIDKeyMapping(source: 1, destination: 2)
        XCTAssertEqual(try NativeCapsMapping.adding(to: [other]), [other, HIDKeyMapping(source: 30064771129, destination: 30064771181)])
    }
    func testConflictingCapsOrF18MappingIsNeverOverwritten() {
        for mapping in [NativeCapsMapping.owned,
                        HIDKeyMapping(source: 30064771129, destination: 3),
                        HIDKeyMapping(source: 30064771181, destination: 4),
                        HIDKeyMapping(source: 5, destination: 30064771181)] {
            XCTAssertThrowsError(try NativeCapsMapping.adding(to: [mapping]))
        }
    }

}
