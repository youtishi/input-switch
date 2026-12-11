import XCTest
@testable import InputSwitchCore

final class NativeIntentTests: XCTestCase {
    func testExplicitRecoveryClearsDisconnectedUSBRecordBeforeRebindingBluetooth() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal(), intent = MemoryIntent()
        let usb = KeyboardBinding(vendorID: 10, productID: 20, locationID: 30, serial: "example-usb", transport: "USB")
        let record = MappingRecoveryRecord(binding: usb, registryID: "abc", original: [])
        journal.record = record
        intent.desired = true
        // The old USB service is gone. Its Bluetooth replacement may have its own unrelated mapping.
        let bluetoothMappings = [HIDKeyMapping(source: 7, destination: 8)]
        backend.snapshot = HIDMappingSnapshot(registryID: "def", mappings: bluetoothMappings)
        backend.readError = NativeCapsMapping.Failure.deviceMissing
        let session = NativeCapsSession(backend: backend, journal: journal)
        let c = NativeIntentController(session: session, intent: intent, binding: usb)

        try c.recover(isRegistryPresent: { id in
            XCTAssertEqual(id, record.registryID)
            XCTAssertFalse(intent.desired)
            return false
        })

        XCTAssertFalse(c.isActive)
        XCTAssertFalse(c.hasRecovery)
        XCTAssertNil(journal.record)
        XCTAssertEqual(backend.readCount, 0)
        XCTAssertEqual(backend.writes, 0)
        XCTAssertEqual(backend.snapshot.mappings, bluetoothMappings)
    }

    func testExplicitRecoveryCannotDropRecordIfOffCouldNotBeSaved() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal(), intent = MemoryIntent()
        let binding = KeyboardBinding(vendorID: 10, productID: 20, locationID: 30)
        let record = MappingRecoveryRecord(binding: binding, registryID: "abc", original: [])
        journal.record = record
        intent.desired = true
        intent.failSave = true
        let c = NativeIntentController(session: NativeCapsSession(backend: backend, journal: journal), intent: intent, binding: binding)
        XCTAssertThrowsError(try c.recover(isRegistryPresent: { _ in
            XCTFail("Must persist OFF before recovery checks")
            return false
        }))
        XCTAssertTrue(c.blocked)
        XCTAssertEqual(journal.record, record)
        XCTAssertEqual(backend.writes, 0)
    }

    func testFailedOffPersistenceBlocksAutomaticRetry() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal(), intent = MemoryIntent()
        let c = NativeIntentController(session: NativeCapsSession(backend: backend, journal: journal), intent: intent,
            binding: KeyboardBinding(vendorID: 1, productID: 2, locationID: 3))
        try c.enable()
        intent.failSave = true
        XCTAssertThrowsError(try c.disable())
        XCTAssertTrue(c.blocked)
    }
    func testSavedOnWaitsForLateKeyboardWithoutBlocking() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal(), intent = MemoryIntent()
        intent.desired = true; backend.readError = NativeCapsMapping.Failure.deviceMissing
        let c = NativeIntentController(session: NativeCapsSession(backend: backend, journal: journal), intent: intent,
            binding: KeyboardBinding(vendorID: 1, productID: 2, locationID: 3))
        XCTAssertThrowsError(try c.start())
        XCTAssertFalse(c.blocked)
        backend.readError = nil
        try c.deviceChanged(isRegistryPresent: { _ in false })
        XCTAssertTrue(c.isActive)
    }
    func testDeviceEventsRespectOffAndBlockConflictsUntilExplicitRetry() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal(), intent = MemoryIntent()
        let c = NativeIntentController(session: NativeCapsSession(backend: backend, journal: journal), intent: intent,
            binding: KeyboardBinding(vendorID: 1, productID: 2, locationID: 3))
        try c.deviceChanged(isRegistryPresent: { _ in false })
        XCTAssertEqual(backend.writes, 0)
        intent.desired = true
        backend.snapshot = HIDMappingSnapshot(registryID: "abc", mappings: [NativeCapsMapping.owned])
        XCTAssertThrowsError(try c.deviceChanged(isRegistryPresent: { _ in false }))
        backend.snapshot = HIDMappingSnapshot(registryID: "abc", mappings: [])
        try c.deviceChanged(isRegistryPresent: { _ in false })
        XCTAssertEqual(backend.writes, 0)
        try c.enable()
        XCTAssertTrue(c.isActive)
    }
    func testClosePersistsOffBeforeFailedRollbackAndQuitKeepsOn() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal(), intent = MemoryIntent()
        let c = NativeIntentController(session: NativeCapsSession(backend: backend, journal: journal), intent: intent,
            binding: KeyboardBinding(vendorID: 1, productID: 2, locationID: 3))
        try c.enable()
        XCTAssertTrue(intent.desired)
        try c.quit()
        XCTAssertTrue(intent.desired)
        XCTAssertFalse(c.isActive)
        try c.start()
        backend.failsWrite = true
        backend.beforeWrite = { XCTAssertFalse(intent.desired) }
        XCTAssertThrowsError(try c.disable())
        XCTAssertFalse(intent.desired)
        let writes = backend.writes
        try c.start()
        XCTAssertEqual(backend.writes, writes)
        XCTAssertTrue(c.hasRecovery)
    }
    func testFreshOffStartupDoesNothingAndSavedOnStartupEnables() throws {
        let backend = MemoryHIDBackend(), journal = MemoryMappingJournal(), intent = MemoryIntent()
        let controller = NativeIntentController(session: NativeCapsSession(backend: backend, journal: journal), intent: intent,
            binding: KeyboardBinding(vendorID: 1, productID: 2, locationID: 3))
        try controller.start()
        XCTAssertEqual(backend.writes, 0)
        intent.desired = true
        try controller.start()
        XCTAssertTrue(controller.isActive)
        XCTAssertEqual(backend.writes, 1)
    }
}
final class MemoryIntent: NativeIntentStore {
    var desired = false
    var failSave = false
    func save(_ value: Bool) throws { if failSave { throw NativeCapsMapping.Failure.verificationFailed }; desired = value }
}
