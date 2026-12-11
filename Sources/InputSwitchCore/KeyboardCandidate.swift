import Foundation

/// Discovery metadata only. A supported physical IOHIDDevice with a nonzero location is required.
public struct KeyboardCandidate: Equatable {
    public let vendor: UInt64, product: UInt64, location: UInt64
    public let name: String, transport: String
    public let bootID: String?
    public let registryID: String?
    public let serial: String?
    public let isHIDDevice: Bool
    public init(vendor: UInt64, product: UInt64, location: UInt64, name: String, transport: String, isHIDDevice: Bool, serial: String? = nil, registryID: String? = nil, bootID: String? = nil) {
        self.bootID = bootID
        self.registryID = registryID
        self.serial = serial?.isEmpty == false ? serial : nil
        self.vendor = vendor; self.product = product; self.location = location
        self.name = name; self.transport = transport; self.isHIDDevice = isHIDDevice
    }
    public var binding: KeyboardBinding { KeyboardBinding(vendorID: vendor, productID: product, locationID: location, serial: serial, transport: transport, instanceID: serial == nil ? registryID : nil, bootID: serial == nil ? bootID : nil) }
    public static func selectable(_ devices: [KeyboardCandidate]) -> [KeyboardCandidate] {
        devices.filter { candidate in
            candidate.isHIDDevice && (candidate.serial != nil || (candidate.registryID != nil && candidate.bootID != nil)) && candidate.vendor > 0 && candidate.product > 0 && candidate.location > 0 &&
            ["USB", "Bluetooth", "Bluetooth Low Energy", "SPI"].contains(candidate.transport) &&
            !candidate.name.hasPrefix("V-") && !candidate.name.lowercased().contains("virtual") &&
            devices.filter { $0.binding.matchingJSON == candidate.binding.matchingJSON }.count == 1
        }
    }
}
