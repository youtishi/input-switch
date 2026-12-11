import Foundation
import IOKit
import InputSwitchCore

/// Watches only arrival/removal of the explicitly bound HID service. No input reports or polling.
final class DeviceWatcher {
    private var port: IONotificationPortRef?
    private var iterators: [io_iterator_t] = []
    private let changed: () -> Void
    static func matching(_ binding: KeyboardBinding) throws -> [String: Any] {
        let props = try JSONSerialization.jsonObject(with: Data(binding.matchingJSON.utf8))
        return ["IOProviderClass": "IOHIDEventService", "IOPropertyMatch": props]
    }
    init(binding: KeyboardBinding, changed: @escaping () -> Void) throws {
        self.changed = changed
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { throw NativeCapsMapping.Failure.verificationFailed }
        self.port = port
        IONotificationPortSetDispatchQueue(port, DispatchQueue.main)
        for event in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            let callback: IOServiceMatchingCallback = { context, iterator in
                while true {
                    let entry = IOIteratorNext(iterator)
                    if entry == 0 { break }
                    IOObjectRelease(entry)
                }
                guard let context else { return }
                let watcher = Unmanaged<DeviceWatcher>.fromOpaque(context).takeUnretainedValue()
                watcher.changed()
            }
            let match = try Self.matching(binding) as CFDictionary
            let code = IOServiceAddMatchingNotification(port, event, match, callback, Unmanaged.passUnretained(self).toOpaque(), &iterator)
            guard code == KERN_SUCCESS else { throw NativeCapsMapping.Failure.verificationFailed }
            iterators.append(iterator)
            // Drain initial match to arm. Startup is handled separately, never from init.
            while true {
                let entry = IOIteratorNext(iterator)
                if entry == 0 { break }
                IOObjectRelease(entry)
            }
        }
    }
    deinit {
        for iterator in iterators { IOObjectRelease(iterator) }
        if let port { IONotificationPortDestroy(port) }
    }
}
