import XCTest
@testable import InputSwitchCore
final class SettingsTests: XCTestCase {
    func testIndependentStoreDefaultsOffPersistsIntentAndRejectsCorruptData() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("settings.json")
        let store = try SettingsStore(url: url)
        XCTAssertFalse(store.desired); XCTAssertNil(store.binding)
        let binding = KeyboardBinding(vendorID: 1, productID: 2, locationID: 3)
        try store.select(binding)
        try store.save(true)
        let next = try SettingsStore(url: url)
        XCTAssertTrue(next.desired); XCTAssertEqual(next.binding, binding)
        XCTAssertThrowsError(try next.select(binding))
        try next.save(false)
        XCTAssertFalse(try SettingsStore(url: url).desired)
        try Data("broken".utf8).write(to: url)
        XCTAssertThrowsError(try SettingsStore(url: url))
    }
}
