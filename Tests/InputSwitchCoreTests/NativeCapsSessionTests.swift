import XCTest
@testable import InputSwitchCore

final class NativeCapsSessionTests: XCTestCase {
    let binding = KeyboardBinding(vendorID: 1, productID: 2, locationID: 3)
    func testEnableJournalsBeforeWritingAndRestoreRemovesOnlyOwnedChange() throws {
        let backend = MemoryHIDBackend(), store = MemoryMappingJournal()
        backend.snapshot = HIDMappingSnapshot(registryID: "abc", mappings: [HIDKeyMapping(source: 1, destination: 2)])
        backend.beforeWrite = { XCTAssertNotNil(store.record) }
        let session = NativeCapsSession(backend: backend, journal: store)
        try session.enable(binding: binding)
        XCTAssertTrue(session.isActive)
        XCTAssertEqual(backend.snapshot.mappings, [HIDKeyMapping(source: 1, destination: 2), NativeCapsMapping.owned])
        backend.snapshot = HIDMappingSnapshot(registryID: "abc", mappings: backend.snapshot.mappings + [HIDKeyMapping(source: 3, destination: 4)])
        try session.restore()
        XCTAssertFalse(session.isActive)
        XCTAssertNil(store.record)
        XCTAssertEqual(backend.snapshot.mappings, [HIDKeyMapping(source: 1, destination: 2), HIDKeyMapping(source: 3, destination: 4)])
    }
    func testUnverifiedWriteDoesNotReportEnabledAndLeavesRecoveryRecord() throws {
        for fails in [false, true] {
            let backend = MemoryHIDBackend(), store = MemoryMappingJournal()
            backend.ignoreWrite = !fails; backend.failsWrite = fails
            let session = NativeCapsSession(backend: backend, journal: store)
            XCTAssertThrowsError(try session.enable(binding: binding))
            XCTAssertFalse(session.isActive)
            XCTAssertNotNil(store.record)
        }
    }

    func testExternalChangeBetweenPreparationAndWriteAbortsWithoutOverwrite() {
        let backend = MemoryHIDBackend(), store = MemoryMappingJournal()
        backend.onRead = { count in
            if count == 2 { backend.snapshot = HIDMappingSnapshot(registryID: "other", mappings: []) }
        }
        let session = NativeCapsSession(backend: backend, journal: store)
        XCTAssertThrowsError(try session.enable(binding: binding))
        XCTAssertEqual(backend.writes, 0)
        XCTAssertFalse(session.isActive)
    }

    func testCrashRecoveryRefusesChangedDeviceOrReplacedOwnedMapping() throws {
        for changeDevice in [false, true] {
            let backend = MemoryHIDBackend(), store = MemoryMappingJournal()
            try NativeCapsSession(backend: backend, journal: store).enable(binding: binding)
            backend.snapshot = HIDMappingSnapshot(registryID: changeDevice ? "different" : "abc", mappings: [HIDKeyMapping(source: NativeCapsMapping.owned.source, destination: 99)])
            let recovery = NativeCapsSession(backend: backend, journal: store)
            XCTAssertFalse(recovery.isActive)
            XCTAssertTrue(recovery.hasRecovery)
            XCTAssertThrowsError(try recovery.enable(binding: binding))
            XCTAssertThrowsError(try recovery.restore())
            XCTAssertEqual(backend.writes, 1)
            XCTAssertNotNil(store.record)
        }
    }

    func testExplicitRecoveryOnPresentServiceRestoresOnlyOwnedMapping() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal()
        let other = HIDKeyMapping(source: 9, destination: 10)
        journal.record = MappingRecoveryRecord(binding: binding, registryID: "abc", original: [])
        backend.snapshot = HIDMappingSnapshot(registryID: "abc", mappings: [NativeCapsMapping.owned, other])
        let session = NativeCapsSession(backend: backend, journal: journal)

        try session.recover(isRegistryPresent: { _ in true })

        XCTAssertEqual(backend.writes, 1)
        XCTAssertEqual(backend.snapshot.mappings, [other])
        XCTAssertNil(journal.record)
    }
    func testExplicitRecoveryKeepsUnverifiedOrUnexpectedLiveServiceRecord() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal()
        let record = MappingRecoveryRecord(binding: binding, registryID: "abc", original: [])
        journal.record = record
        backend.snapshot = HIDMappingSnapshot(registryID: "def", mappings: [NativeCapsMapping.owned])
        let session = NativeCapsSession(backend: backend, journal: journal)

        XCTAssertThrowsError(try session.recover(isRegistryPresent: { _ in throw NativeCapsMapping.Failure.verificationFailed }))
        XCTAssertEqual(backend.readCount, 0)
        XCTAssertThrowsError(try session.recover(isRegistryPresent: { _ in true }))
        XCTAssertEqual(backend.writes, 0)
        XCTAssertEqual(journal.record, record)
    }

    func testRepeatedEnableAndFailedRestoreKeepOwnershipRecord() throws {
        let backend = MemoryHIDBackend(), store = MemoryMappingJournal()
        let session = NativeCapsSession(backend: backend, journal: store)
        try session.enable(binding: binding)
        XCTAssertThrowsError(try session.enable(binding: binding))
        XCTAssertEqual(backend.writes, 1)
        backend.ignoreWrite = true
        XCTAssertThrowsError(try session.restore())
        XCTAssertNotNil(store.record)
        backend.ignoreWrite = false
        try session.restore()
        XCTAssertNil(store.record)
        XCTAssertEqual(backend.snapshot.mappings, [])
    }
    func testAlreadyAbsentOwnedMapClearsRecordWithoutWritingOtherMaps() throws {
        let backend = MemoryHIDBackend(), store = MemoryMappingJournal()
        try NativeCapsSession(backend: backend, journal: store).enable(binding: binding)
        let external = HIDKeyMapping(source: 9, destination: 10)
        backend.snapshot = HIDMappingSnapshot(registryID: "abc", mappings: [external])
        try NativeCapsSession(backend: backend, journal: store).restore()
        XCTAssertEqual(backend.writes, 1)
        XCTAssertEqual(backend.snapshot.mappings, [external])
        XCTAssertNil(store.record)
    }

    func testNewLaunchWithOldCandidateJournalNeverAutomaticallyMapsOrRestores() throws {
        let fixture = Data(#"{"binding":{"vendorID":1,"productID":2,"locationID":3},"registryID":"abc","original":[{"source":1,"destination":2}]}"#.utf8)
        let store = MemoryMappingJournal(), backend = MemoryHIDBackend()
        store.record = try JSONDecoder().decode(MappingRecoveryRecord.self, from: fixture)
        let session = NativeCapsSession(backend: backend, journal: store)
        XCTAssertFalse(session.isActive)
        XCTAssertTrue(session.hasRecovery)
        XCTAssertEqual(backend.readCount, 0)
        XCTAssertEqual(backend.writes, 0)
        XCTAssertThrowsError(try session.enable(binding: binding))
        XCTAssertEqual(backend.readCount, 0)
        XCTAssertEqual(try JSONDecoder().decode(MappingRecoveryRecord.self, from: JSONEncoder().encode(store.record!)), store.record)
    }

}

final class MemoryHIDBackend: HIDMappingBackend {
    var snapshot = HIDMappingSnapshot(registryID: "abc", mappings: [])
    var beforeWrite: (() -> Void)?
    var writes = 0
    var failsWrite = false
    var ignoreWrite = false
    var readCount = 0
    var readError: Error?
    var onRead: ((Int) -> Void)?
    func read(binding: KeyboardBinding) throws -> HIDMappingSnapshot { readCount += 1; if let readError { throw readError }; onRead?(readCount); return snapshot }
    func write(binding: KeyboardBinding, mappings: [HIDKeyMapping]) throws {
        writes += 1; beforeWrite?()
        if failsWrite { throw NativeCapsMapping.Failure.verificationFailed }
        if !ignoreWrite { snapshot = HIDMappingSnapshot(registryID: snapshot.registryID, mappings: mappings) }
    }
}
final class MemoryMappingJournal: MappingJournal {
    var record: MappingRecoveryRecord?
    func load() throws -> MappingRecoveryRecord? { record }
    func create(_ record: MappingRecoveryRecord) throws { if self.record != nil { throw NativeCapsMapping.Failure.pendingRecovery }; self.record = record }
    func remove(_ expected: MappingRecoveryRecord) throws { XCTAssertEqual(record, expected); record = nil }
}
