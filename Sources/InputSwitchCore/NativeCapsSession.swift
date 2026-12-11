import Foundation

public struct KeyboardBinding: Codable, Equatable {
    public let vendorID: UInt64
    public let productID: UInt64
    public let locationID: UInt64
    public let bootID: String?
    public let instanceID: String?
    public let serial: String?
    public let transport: String?
    public init(vendorID: UInt64, productID: UInt64, locationID: UInt64, serial: String? = nil, transport: String? = nil, instanceID: String? = nil, bootID: String? = nil) {
        self.vendorID = vendorID; self.productID = productID; self.locationID = locationID
        self.serial = serial; self.transport = transport; self.instanceID = instanceID; self.bootID = bootID
    }
    public var matchingJSON: String {
        var properties: [String: Any] = ["VendorID": vendorID, "ProductID": productID, "LocationID": locationID, "PrimaryUsagePage": 1, "PrimaryUsage": 6]
        if let serial { properties["SerialNumber"] = serial }
        if let transport { properties["Transport"] = transport }
        // JSONSerialization handles quoted serial numbers; these values are always JSON-compatible.
        return String(data: try! JSONSerialization.data(withJSONObject: properties, options: .sortedKeys), encoding: .utf8)!
    }
}
public struct MappingRecoveryRecord: Codable, Equatable {
    public let binding: KeyboardBinding
    public let registryID: String
    public let original: [HIDKeyMapping]
}
public protocol HIDMappingBackend {
    func read(binding: KeyboardBinding) throws -> HIDMappingSnapshot
    func write(binding: KeyboardBinding, mappings: [HIDKeyMapping]) throws
}
public protocol MappingJournal {
    func load() throws -> MappingRecoveryRecord?
    func create(_ record: MappingRecoveryRecord) throws
    func remove(_ expected: MappingRecoveryRecord) throws
}

/// Manual lifecycle only. Construction never reads/writes HID or restores a journal.
public final class NativeCapsSession {
    private let backend: HIDMappingBackend
    private let journal: MappingJournal
    private var ownedRecord: MappingRecoveryRecord?
    public private(set) var isActive = false
    public init(backend: HIDMappingBackend, journal: MappingJournal) { self.backend = backend; self.journal = journal }
    public var hasRecovery: Bool {
        do { return try journal.load() != nil } catch { return true }
    }
    public func enable(binding: KeyboardBinding) throws {
        guard try journal.load() == nil else { throw NativeCapsMapping.Failure.pendingRecovery }
        let before = try backend.read(binding: binding)
        let after = try NativeCapsMapping.adding(to: before.mappings)
        let record = MappingRecoveryRecord(binding: binding, registryID: before.registryID, original: before.mappings)
        try journal.create(record)
        guard try backend.read(binding: binding) == before else { throw NativeCapsMapping.Failure.changedExternally }
        try backend.write(binding: binding, mappings: after)
        let verified = try backend.read(binding: binding)
        guard verified == HIDMappingSnapshot(registryID: before.registryID, mappings: after) else {
            throw NativeCapsMapping.Failure.verificationFailed
        }
        ownedRecord = record
        isActive = true
    }
    /// Only records verified by this running process may be retired on a proven reconnect.
    /// Legacy/crash records remain explicit recovery; construction never claims ownership.
    public func reconcile(binding: KeyboardBinding, isRegistryPresent: (String) throws -> Bool) throws {
        isActive = false
        guard let record = ownedRecord else {
            try enable(binding: binding)
            return
        }
        guard record.binding == binding, try journal.load() == record else { throw NativeCapsMapping.Failure.changedExternally }
        let fresh = try backend.read(binding: binding)
        if fresh.registryID == record.registryID {
            guard fresh.mappings.filter({ $0 == NativeCapsMapping.owned }).count == 1 else { throw NativeCapsMapping.Failure.changedExternally }
            _ = try NativeCapsMapping.adding(to: fresh.mappings.filter { $0 != NativeCapsMapping.owned })
            isActive = true
            return
        }
        guard binding.serial?.isEmpty == false, try !isRegistryPresent(record.registryID) else { throw NativeCapsMapping.Failure.changedExternally }
        _ = try NativeCapsMapping.adding(to: fresh.mappings)
        guard try backend.read(binding: binding) == fresh, try !isRegistryPresent(record.registryID) else {
            throw NativeCapsMapping.Failure.changedExternally
        }
        try journal.remove(record)
        ownedRecord = nil
        try enable(binding: binding)
    }
    /// Explicit recovery may retire a disconnected service's record without writing any mapping.
    /// macOS drops per-service mappings when the service goes away (Apple TN2450).
    public func recover(isRegistryPresent: (String) throws -> Bool) throws {
        isActive = false
        guard let record = try journal.load() else { return }
        if try isRegistryPresent(record.registryID) {
            try restore(record)
        } else {
            try journal.remove(record)
            ownedRecord = nil
        }
    }
    public func restore() throws {
        isActive = false
        guard let record = try journal.load() else { return }
        try restore(record)
    }
    private func restore(_ record: MappingRecoveryRecord) throws {
        let current = try backend.read(binding: record.binding)
        guard current.registryID == record.registryID else { throw NativeCapsMapping.Failure.changedExternally }
        let capsMappings = current.mappings.filter { $0.source == NativeCapsMapping.owned.source }
        guard capsMappings.isEmpty || capsMappings == [NativeCapsMapping.owned] else { throw NativeCapsMapping.Failure.conflict }
        let remaining = current.mappings.filter { $0 != NativeCapsMapping.owned }
        guard try backend.read(binding: record.binding) == current else { throw NativeCapsMapping.Failure.changedExternally }
        if remaining != current.mappings {
            try backend.write(binding: record.binding, mappings: remaining)
        }
        guard try backend.read(binding: record.binding) == HIDMappingSnapshot(registryID: record.registryID, mappings: remaining) else {
            throw NativeCapsMapping.Failure.verificationFailed
        }
        try journal.remove(record)
        ownedRecord = nil
    }
}
