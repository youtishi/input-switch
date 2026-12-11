import XCTest
@testable import InputSwitchCore
final class ReconnectTests: XCTestCase {
    let binding = KeyboardBinding(vendorID: 1, productID: 2, locationID: 3, serial: "known", transport: "USB")
    func testPendingCrashRecordIsNeverAdoptedOrRetired() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal()
        try NativeCapsSession(backend: backend, journal: journal).enable(binding: binding)
        backend.snapshot = HIDMappingSnapshot(registryID: "def", mappings: [])
        let next = NativeCapsSession(backend: backend, journal: journal)
        XCTAssertThrowsError(try next.reconcile(binding: binding, isRegistryPresent: { _ in false }))
        XCTAssertEqual(backend.writes, 1)
        XCTAssertEqual(journal.record?.registryID, "abc")
    }
    func testNoSerialOrConflictingNewServiceKeepsRecordAndWritesNothing() throws {
        for hasSerial in [false, true] {
            let key = KeyboardBinding(vendorID: 1, productID: 2, locationID: 3, serial: hasSerial ? "known" : nil)
            let backend = MemoryHIDBackend(), journal = MemoryMappingJournal()
            let session = NativeCapsSession(backend: backend, journal: journal)
            try session.enable(binding: key)
            backend.snapshot = HIDMappingSnapshot(registryID: "def", mappings: hasSerial ? [NativeCapsMapping.owned] : [])
            XCTAssertThrowsError(try session.reconcile(binding: key, isRegistryPresent: { _ in false }))
            XCTAssertFalse(session.isActive)
            XCTAssertEqual(backend.writes, 1)
            XCTAssertEqual(journal.record?.registryID, "abc")
        }
    }
    func testRemovalDoesNotClaimActiveAndReconnectionCanSafelyResume() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal()
        let session = NativeCapsSession(backend: backend, journal: journal)
        try session.enable(binding: binding)
        backend.readError = NativeCapsMapping.Failure.deviceMissing
        XCTAssertThrowsError(try session.reconcile(binding: binding, isRegistryPresent: { _ in false }))
        XCTAssertFalse(session.isActive)
        backend.readError = nil
        backend.snapshot = HIDMappingSnapshot(registryID: "def", mappings: [])
        try session.reconcile(binding: binding, isRegistryPresent: { _ in false })
        XCTAssertTrue(session.isActive)
    }
    func testReconnectOnlyOwnVerifiedRecordAndProvenAbsentOldService() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal()
        let session = NativeCapsSession(backend: backend, journal: journal)
        try session.enable(binding: binding)
        backend.snapshot = HIDMappingSnapshot(registryID: "def", mappings: [])
        XCTAssertThrowsError(try session.reconcile(binding: binding, isRegistryPresent: { _ in true }))
        XCTAssertEqual(backend.writes, 1)
        try session.reconcile(binding: binding, isRegistryPresent: { id in XCTAssertEqual(id, "abc"); return false })
        XCTAssertEqual(backend.writes, 2)
        XCTAssertTrue(session.isActive)
        XCTAssertEqual(journal.record?.registryID, "def")
    }
}
