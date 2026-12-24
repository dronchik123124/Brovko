import LiveNotchCore
import Foundation
import IOKit
import IOKit.hid

/// Keyboards, mice and trackpads from the registry of the system. It only looks at the list and never opens a device,
/// so macOS has nothing to ask a permission for.
@MainActor
final class InputDevices {
    var changed: () -> Void = {}

    private static let keys = [
        kIOHIDTransportKey, kIOHIDProductKey, kIOHIDPrimaryUsagePageKey, kIOHIDPrimaryUsageKey, kIOHIDSerialNumberKey, "DeviceAddress",
    ]

    private var port: IONotificationPortRef?
    private var iterators: [io_iterator_t] = []

    static var all: [DeviceSighting] {
        var iterator = io_iterator_t()
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(kIOHIDDeviceKey), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [DeviceSighting] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            var properties: [String: Any] = [:]
            for key in keys { properties[key] = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }
            // Below the device there is a driver, and the driver knows the battery
            properties["BatteryPercent"] = IORegistryEntrySearchCFProperty(
                service, kIOServicePlane, "BatteryPercent" as CFString, kCFAllocatorDefault, IOOptionBits(kIORegistryIterateRecursively)
            )
            if let sighting = DeviceSighting(input: properties) { found.append(sighting) }
        }
        return found
    }

    func start() {
        guard port == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        self.port = port
        IONotificationPortSetDispatchQueue(port, .main)
        let context = Unmanaged.passUnretained(self).toOpaque()
        for kind in [kIOMatchedNotification, kIOTerminatedNotification] {
            var iterator = io_iterator_t()
            let result = IOServiceAddMatchingNotification(port, kind, IOServiceMatching(kIOHIDDeviceKey), { context, iterator in
                InputDevices.empty(iterator)
                guard let context else { return }
                let devices = Unmanaged<InputDevices>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated { devices.changed() }
            }, context, &iterator)
            guard result == KERN_SUCCESS else { continue }
            // The next call comes only after everything was taken out
            Self.empty(iterator)
            iterators.append(iterator)
        }
    }

    func stop() {
        iterators.forEach { IOObjectRelease($0) }
        iterators = []
        if let port { IONotificationPortDestroy(port) }
        port = nil
    }

    nonisolated private static func empty(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }
}
