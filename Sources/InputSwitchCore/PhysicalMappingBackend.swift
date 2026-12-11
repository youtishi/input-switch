import Foundation
public struct KeyboardService {
    public let candidate: KeyboardCandidate
    public let registryID: String
    public init(candidate: KeyboardCandidate, registryID: String) { self.candidate = candidate; self.registryID = registryID }
}
/// Revalidates exact physical identity immediately before every hidutil read/write.
public final class PhysicalMappingBackend: HIDMappingBackend {
    private let backend: HIDMappingBackend
    private let inventory: () throws -> [KeyboardService]
    public init(backend: HIDMappingBackend, inventory: @escaping () throws -> [KeyboardService]) {
        self.backend = backend; self.inventory = inventory
    }
    public func read(binding: KeyboardBinding) throws -> HIDMappingSnapshot {
        let all = try inventory()
        let matching = all.filter { $0.candidate.binding == binding }
        guard !matching.isEmpty else { throw NativeCapsMapping.Failure.deviceMissing }
        guard matching.count == 1, KeyboardCandidate.selectable(all.map(\.candidate)).contains(matching[0].candidate) else {
            throw NativeCapsMapping.Failure.ambiguousDevice
        }
        let snapshot = try backend.read(binding: binding)
        guard snapshot.registryID.lowercased() == matching[0].registryID.lowercased() else { throw NativeCapsMapping.Failure.changedExternally }
        return snapshot
    }
    public func write(binding: KeyboardBinding, mappings: [HIDKeyMapping]) throws {
        _ = try read(binding: binding)
        try backend.write(binding: binding, mappings: mappings)
    }
}
