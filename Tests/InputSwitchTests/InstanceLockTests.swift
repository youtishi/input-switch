import XCTest
@testable import InputSwitch
final class InstanceLockTests: XCTestCase {
    func testSecondInstanceCannotClaimOrUnlinkFirstLock() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("instance.lock")
        var first: InstanceLock? = try InstanceLock(url: url)
        XCTAssertNotNil(first)
        XCTAssertThrowsError(try InstanceLock(url: url))
        first = nil
        let next = try InstanceLock(url: url)
        XCTAssertNotNil(next)
    }
}
