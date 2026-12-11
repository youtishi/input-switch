import Foundation
import IOKit
import InputSwitchCore

enum KeyboardDiscovery {
    static func decode(_ properties: [String: Any], registryID: UInt64, physicalAncestor: Bool, bootID: String? = nil) -> KeyboardService? {
        func number(_ key: String) -> UInt64 { (properties[key] as? NSNumber)?.uint64Value ?? 0 }
        guard number("PrimaryUsagePage") == 1, number("PrimaryUsage") == 6 else { return nil }
        let candidate = KeyboardCandidate(vendor: number("VendorID"), product: number("ProductID"), location: number("LocationID"),
            name: properties["Product"] as? String ?? "未命名键盘", transport: properties["Transport"] as? String ?? "",
            isHIDDevice: physicalAncestor, serial: properties["SerialNumber"] as? String, registryID: String(registryID, radix: 16), bootID: bootID)
        return KeyboardService(candidate: candidate, registryID: String(registryID, radix: 16))
    }
    static func list() throws -> [KeyboardService] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOHIDEventService"), &iterator) == KERN_SUCCESS else {
            throw NativeCapsMapping.Failure.verificationFailed
        }
        defer { IOObjectRelease(iterator) }
        var result: [KeyboardService] = []
        while true {
            let entry = IOIteratorNext(iterator)
            if entry == 0 { break }
            defer { IOObjectRelease(entry) }
            var props: Unmanaged<CFMutableDictionary>?
            var id: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(entry, &id) == KERN_SUCCESS,
                  IORegistryEntryCreateCFProperties(entry, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let properties = props?.takeRetainedValue() as? [String: Any] else {
                throw NativeCapsMapping.Failure.malformedOutput
            }
            if let device = decode(properties, registryID: id, physicalAncestor: hasPhysicalAncestor(entry), bootID: bootSession()) { result.append(device) }
        }
        return result
    }
    private static func bootSession() -> String? {
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }
    private static func hasPhysicalAncestor(_ entry: io_registry_entry_t) -> Bool {
        var child = entry
        IOObjectRetain(child)
        defer { IOObjectRelease(child) }
        for _ in 0..<32 {
            if IOObjectConformsTo(child, "IOHIDDevice") != 0 { return true }
            var parent: io_registry_entry_t = 0
            guard IORegistryEntryGetParentEntry(child, kIOServicePlane, &parent) == KERN_SUCCESS else { return false }
            IOObjectRelease(child); child = parent
        }
        return false
    }
    static func isRegistryPresent(_ hex: String) throws -> Bool {
        guard let id = UInt64(hex, radix: 16), id != 0, let match = IORegistryEntryIDMatching(id) else { throw NativeCapsMapping.Failure.malformedOutput }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, match, &iterator) == KERN_SUCCESS else { throw NativeCapsMapping.Failure.verificationFailed }
        // An exact registry-ID lookup can succeed without allocating an iterator when the service is gone.
        guard iterator != 0 else { return false }
        defer { IOObjectRelease(iterator) }
        let entry = IOIteratorNext(iterator)
        if entry != 0 { IOObjectRelease(entry); return true }
        guard IOIteratorIsValid(iterator) != 0 else { throw NativeCapsMapping.Failure.verificationFailed }
        return false
    }
}
