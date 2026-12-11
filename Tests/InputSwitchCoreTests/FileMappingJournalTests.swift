import Foundation
import XCTest
@testable import InputSwitchCore

final class FileMappingJournalTests: XCTestCase {
    func testJournalSurvivesRecreationAndNeverOverwritesPendingRecord() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("recovery.json")
        let journal = FileMappingJournal(url: url)
        let record = MappingRecoveryRecord(binding: KeyboardBinding(vendorID: 76, productID: 666, locationID: 1), registryID: "abc", original: [])
        XCTAssertNil(try journal.load())
        try journal.create(record)
        XCTAssertEqual(try FileMappingJournal(url: url).load(), record)
        XCTAssertThrowsError(try journal.create(record))
        try journal.remove(record)
        XCTAssertNil(try journal.load())
        try Data("broken".utf8).write(to: url)
        XCTAssertThrowsError(try journal.load())
    }
}
